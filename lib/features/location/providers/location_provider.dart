import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_constants.dart';
import '../services/location_service.dart';
import '../services/geofence_manager.dart';

class LocationState {
  final double latitude;
  final double longitude;
  final double distanceMeters;
  final bool isInsideOffice;
  final double accuracy;
  final bool isGpsEnabled;
  final bool isMocking;
  final bool isLoading;
  final String? message;

  const LocationState({
    this.latitude = AppConstants.fallbackOfficeLat,
    this.longitude = AppConstants.fallbackOfficeLng,
    this.distanceMeters = 35.0,
    this.isInsideOffice = true,
    this.accuracy = 10.0,
    this.isGpsEnabled = true,
    this.isMocking = false,
    this.isLoading = false,
    this.message,
  });

  LocationState copyWith({
    double? latitude,
    double? longitude,
    double? distanceMeters,
    bool? isInsideOffice,
    double? accuracy,
    bool? isGpsEnabled,
    bool? isMocking,
    bool? isLoading,
    String? message,
  }) {
    return LocationState(
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      distanceMeters: distanceMeters ?? this.distanceMeters,
      isInsideOffice: isInsideOffice ?? this.isInsideOffice,
      accuracy: accuracy ?? this.accuracy,
      isGpsEnabled: isGpsEnabled ?? this.isGpsEnabled,
      isMocking: isMocking ?? this.isMocking,
      isLoading: isLoading ?? this.isLoading,
      message: message,
    );
  }
}

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

final geofenceManagerProvider = Provider<GeofenceManager>((ref) {
  final loc = ref.watch(locationServiceProvider);
  return GeofenceManager(loc);
});

class LocationNotifier extends StateNotifier<LocationState> {
  final LocationService _locationService;

  LocationNotifier(this._locationService) : super(const LocationState());

  Future<void> updateCurrentLocation({
    required double officeLat,
    required double officeLng,
    double radiusMeters = 100.0,
  }) async {
    state = state.copyWith(isLoading: true);
    final result = await _locationService.getCurrentLocation(
      officeLat: officeLat,
      officeLng: officeLng,
      radiusMeters: radiusMeters,
    );

    state = state.copyWith(
      latitude: result.latitude,
      longitude: result.longitude,
      distanceMeters: result.distanceMeters,
      isInsideOffice: result.isInsideOffice,
      accuracy: result.accuracy,
      isGpsEnabled: result.isGpsEnabled,
      isLoading: false,
      message: result.errorMessage,
    );
  }

  /// Simulate employee inside office (distance ~25m) for testing
  void simulateInsideOffice({
    required double officeLat,
    required double officeLng,
  }) {
    // Offset slightly by ~0.0002 deg (~22 meters)
    final simLat = officeLat + 0.00015;
    final simLng = officeLng + 0.00015;

    _locationService.setMockLocation(lat: simLat, lng: simLng, enabled: true);
    updateCurrentLocation(officeLat: officeLat, officeLng: officeLng);
    state = state.copyWith(isMocking: true);
  }

  /// Simulate employee outside office (distance ~450m) for testing
  void simulateOutsideOffice({
    required double officeLat,
    required double officeLng,
  }) {
    // Offset by ~0.004 deg (~450 meters)
    final simLat = officeLat + 0.0040;
    final simLng = officeLng + 0.0040;

    _locationService.setMockLocation(lat: simLat, lng: simLng, enabled: true);
    updateCurrentLocation(officeLat: officeLat, officeLng: officeLng);
    state = state.copyWith(isMocking: true);
  }

  void resetSimulation({
    required double officeLat,
    required double officeLng,
  }) {
    _locationService.resetMockLocation();
    state = state.copyWith(isMocking: false);
    updateCurrentLocation(officeLat: officeLat, officeLng: officeLng);
  }
}

final locationProvider = StateNotifierProvider<LocationNotifier, LocationState>((ref) {
  final service = ref.watch(locationServiceProvider);
  return LocationNotifier(service);
});

