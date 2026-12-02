import 'dart:async';
import 'package:flutter/foundation.dart';
import '../../../core/constants/app_constants.dart';
import 'location_service.dart';

typedef OnGeofenceExitConfirmed = void Function();
typedef OnGeofenceEntryConfirmed = void Function();

class GeofenceManager {
  final LocationService _locationService;
  Timer? _exitStabilityTimer;
  Timer? _entryStabilityTimer;

  bool _isMonitoring = false;
  bool _currentlyInside = true;

  OnGeofenceExitConfirmed? onExitConfirmed;
  OnGeofenceEntryConfirmed? onEntryConfirmed;

  GeofenceManager(this._locationService);

  bool get isMonitoring => _isMonitoring;

  /// Notify that employee has initiated a break or outdoor office duty
  void markOutside() {
    _currentlyInside = false;
    _exitStabilityTimer?.cancel();
    _exitStabilityTimer = null;
    debugPrint('[GeofenceManager] Marked outside for break/official duty monitoring.');
  }

  /// Trigger immediate entry confirmation (for fast auto-detection)
  void triggerImmediateEntry() {
    _currentlyInside = true;
    _exitStabilityTimer?.cancel();
    _exitStabilityTimer = null;
    _entryStabilityTimer?.cancel();
    _entryStabilityTimer = null;
    onEntryConfirmed?.call();
    debugPrint('[GeofenceManager] Immediate entry triggered.');
  }

  /// Start monitoring geofence only after successful manual check-in
  void startMonitoring({
    required double officeLat,
    required double officeLng,
    double radiusMeters = AppConstants.defaultOfficeRadiusMeters,
    required OnGeofenceExitConfirmed onExit,
    required OnGeofenceEntryConfirmed onEntry,
  }) {
    if (_isMonitoring) return;

    _isMonitoring = true;
    onExitConfirmed = onExit;
    onEntryConfirmed = onEntry;
    _currentlyInside = true;

    _locationService.startPositionStream(
      officeLat: officeLat,
      officeLng: officeLng,
      radiusMeters: radiusMeters,
      onLocationUpdate: _handleLocationUpdate,
    );
    debugPrint('[GeofenceManager] Started geofence monitoring.');
  }

  void _handleLocationUpdate(LocationResult result) {
    if (!_isMonitoring) return;

    if (!result.isInsideOffice) {
      // Employee is OUTSIDE office
      _entryStabilityTimer?.cancel();
      _entryStabilityTimer = null;

      if (_currentlyInside && _exitStabilityTimer == null) {
        debugPrint('[GeofenceManager] Outside detected. Verifying exit...');
        // Responsive 5-second exit verification for automatic break
        _exitStabilityTimer = Timer(
          const Duration(seconds: 5),
          () {
            debugPrint('[GeofenceManager] Exit confirmed! Triggering automatic break.');
            _currentlyInside = false;
            _exitStabilityTimer = null;
            onExitConfirmed?.call();
          },
        );
      }
    } else {
      // Employee is INSIDE office
      _exitStabilityTimer?.cancel();
      _exitStabilityTimer = null;

      if (!_currentlyInside && _entryStabilityTimer == null) {
        debugPrint('[GeofenceManager] Inside detected. Verifying entry...');
        // Fast 10-second verification upon returning inside office
        _entryStabilityTimer = Timer(
          const Duration(seconds: 10),
          () {
            debugPrint('[GeofenceManager] Entry confirmed! Ending break/office duty and resuming work.');
            _currentlyInside = true;
            _entryStabilityTimer = null;
            onEntryConfirmed?.call();
          },
        );
      }
    }
  }

  /// Stop monitoring immediately upon checkout
  void stopMonitoring() {
    _isMonitoring = false;
    _exitStabilityTimer?.cancel();
    _exitStabilityTimer = null;
    _entryStabilityTimer?.cancel();
    _entryStabilityTimer = null;
    _locationService.stopPositionStream();
    debugPrint('[GeofenceManager] Stopped geofence monitoring.');
  }
}

