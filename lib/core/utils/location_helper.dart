import 'dart:math' as math;

class LocationHelper {
  /// Earth's radius in meters
  static const double earthRadiusMeters = 6371000.0;

  /// Calculate Haversine distance between two coordinates in meters
  static double calculateDistanceMeters({
    required double lat1,
    required double lon1,
    required double lat2,
    required double lon2,
  }) {
    final dLat = _degreesToRadians(lat2 - lat1);
    final dLon = _degreesToRadians(lon2 - lon1);

    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degreesToRadians(lat1)) *
            math.cos(_degreesToRadians(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);

    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  static double _degreesToRadians(double degrees) {
    return degrees * (math.pi / 180.0);
  }

  /// Determines if current coordinates are within the office radius (default 100m)
  static bool isWithinRadius({
    required double currentLat,
    required double currentLon,
    required double officeLat,
    required double officeLon,
    double radiusMeters = 100.0,
  }) {
    final distance = calculateDistanceMeters(
      lat1: currentLat,
      lon1: currentLon,
      lat2: officeLat,
      lon2: officeLon,
    );
    return distance <= radiusMeters;
  }
}

