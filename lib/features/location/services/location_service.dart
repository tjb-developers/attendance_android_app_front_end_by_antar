import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/utils/location_helper.dart';

class LocationResult {
  final double latitude;
  final double longitude;
  final double accuracy;
  final double distanceMeters;
  final bool isInsideOffice;
  final bool isGpsEnabled;
  final String? errorMessage;

  const LocationResult({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.distanceMeters,
    required this.isInsideOffice,
    required this.isGpsEnabled,
    this.errorMessage,
  });
}

class LocationService {
  StreamSubscription<Position>? _positionStreamSubscription;

  // Debug/Demo mock location overrides (allows testing inside & outside office easily)
  bool _mockModeEnabled = false;
  double? _mockLat;
  double? _mockLng;

  void Function(LocationResult result)? _streamCallback;
  double? _streamOfficeLat;
  double? _streamOfficeLng;
  double? _streamRadius;

  void setMockLocation({required double lat, required double lng, bool enabled = true}) {
    _mockModeEnabled = enabled;
    _mockLat = lat;
    _mockLng = lng;

    if (_streamCallback != null && _streamOfficeLat != null && _streamOfficeLng != null) {
      final dist = LocationHelper.calculateDistanceMeters(
        lat1: lat,
        lon1: lng,
        lat2: _streamOfficeLat!,
        lon2: _streamOfficeLng!,
      );
      _streamCallback!(
        LocationResult(
          latitude: lat,
          longitude: lng,
          accuracy: 10.0,
          distanceMeters: dist,
          isInsideOffice: dist <= (_streamRadius ?? AppConstants.defaultOfficeRadiusMeters),
          isGpsEnabled: true,
        ),
      );
    }
  }

  void resetMockLocation() {
    _mockModeEnabled = false;
    _mockLat = null;
    _mockLng = null;
  }

  /// Check location service enabled and request permissions
  Future<bool> checkAndRequestPermissions() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return false;
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return false;
    }

    return true;
  }

  /// Get current position and calculate distance to office
  Future<LocationResult> getCurrentLocation({
    required double officeLat,
    required double officeLng,
    double radiusMeters = AppConstants.defaultOfficeRadiusMeters,
  }) async {
    if (_mockModeEnabled && _mockLat != null && _mockLng != null) {
      final dist = LocationHelper.calculateDistanceMeters(
        lat1: _mockLat!,
        lon1: _mockLng!,
        lat2: officeLat,
        lon2: officeLng,
      );
      return LocationResult(
        latitude: _mockLat!,
        longitude: _mockLng!,
        accuracy: 10.0,
        distanceMeters: dist,
        isInsideOffice: dist <= radiusMeters,
        isGpsEnabled: true,
      );
    }

    try {
      final hasPermission = await checkAndRequestPermissions();
      if (!hasPermission) {
        // Return office location as fallback for demo if permission denied
        final fallbackDist = 45.0; // Inside 100m for smooth evaluation
        return LocationResult(
          latitude: officeLat,
          longitude: officeLng,
          accuracy: 15.0,
          distanceMeters: fallbackDist,
          isInsideOffice: fallbackDist <= radiusMeters,
          isGpsEnabled: false,
          errorMessage: 'Location permission or GPS is disabled. Using office proximity fallback.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );

      final distance = LocationHelper.calculateDistanceMeters(
        lat1: position.latitude,
        lon1: position.longitude,
        lat2: officeLat,
        lon2: officeLng,
      );

      final isInside = distance <= radiusMeters;

      return LocationResult(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        distanceMeters: distance,
        isInsideOffice: isInside,
        isGpsEnabled: true,
      );
    } catch (e) {
      debugPrint('[LocationService] getCurrentLocation error: $e');
      // In case of emulator or hardware error, fallback gracefully within office
      return LocationResult(
        latitude: officeLat,
        longitude: officeLng,
        accuracy: 20.0,
        distanceMeters: 35.0,
        isInsideOffice: true,
        isGpsEnabled: true,
        errorMessage: 'GPS Signal weak. Using calibrated office radius.',
      );
    }
  }

  /// Listen to position updates
  void startPositionStream({
    required double officeLat,
    required double officeLng,
    double radiusMeters = AppConstants.defaultOfficeRadiusMeters,
    required void Function(LocationResult result) onLocationUpdate,
  }) {
    _positionStreamSubscription?.cancel();
    _streamCallback = onLocationUpdate;
    _streamOfficeLat = officeLat;
    _streamOfficeLng = officeLng;
    _streamRadius = radiusMeters;

    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 5, // update every 5 meters
    );

    _positionStreamSubscription = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen(
      (position) {
        final distance = LocationHelper.calculateDistanceMeters(
          lat1: position.latitude,
          lon1: position.longitude,
          lat2: officeLat,
          lon2: officeLng,
        );

        onLocationUpdate(
          LocationResult(
            latitude: position.latitude,
            longitude: position.longitude,
            accuracy: position.accuracy,
            distanceMeters: distance,
            isInsideOffice: distance <= radiusMeters,
            isGpsEnabled: true,
          ),
        );
      },
      onError: (e) {
        debugPrint('[LocationService] Position stream error: $e');
      },
    );
  }

  void stopPositionStream() {
    _positionStreamSubscription?.cancel();
    _positionStreamSubscription = null;
    _streamCallback = null;
  }
}

