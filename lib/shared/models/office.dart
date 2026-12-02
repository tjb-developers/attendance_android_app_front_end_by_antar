import '../../core/constants/app_constants.dart';

class Office {
  final String id;
  final String officeName;
  final String address;
  final double latitude;
  final double longitude;
  final double radiusMeters;
  final String timeZone;
  final List<int> workingDays;
  final int standardBreakAllowanceMinutes;
  final int breakGracePeriodMinutes;

  const Office({
    required this.id,
    required this.officeName,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.radiusMeters = 100.0,
    this.timeZone = 'Asia/Kolkata',
    this.workingDays = const [1, 2, 3, 4, 5],
    this.standardBreakAllowanceMinutes = 60,
    this.breakGracePeriodMinutes = 15,
  });

  factory Office.fromJson(Map<String, dynamic> json) {
    final parsedLat = (json['latitude'] as num?)?.toDouble();
    final parsedLng = (json['longitude'] as num?)?.toDouble();
    return Office(
      id: (json['id'] ?? json['office_id'] ?? '').toString(),
      officeName: (json['office_name'] ?? json['officeName'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      latitude: (parsedLat != null && parsedLat != 0.0)
          ? parsedLat
          : AppConstants.fallbackOfficeLat,
      longitude: (parsedLng != null && parsedLng != 0.0)
          ? parsedLng
          : AppConstants.fallbackOfficeLng,
      radiusMeters: (json['radius_meters'] as num?)?.toDouble() ?? 100.0,
      timeZone: (json['time_zone'] ?? 'Asia/Kolkata').toString(),
      workingDays:
          (json['working_days'] as List<dynamic>?)
              ?.map((e) => e as int)
              .toList() ??
          const [1, 2, 3, 4, 5],
      standardBreakAllowanceMinutes:
          json['standard_break_allowance_minutes'] as int? ?? 60,
      breakGracePeriodMinutes: json['break_grace_period_minutes'] as int? ?? 15,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'office_name': officeName,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'radius_meters': radiusMeters,
      'time_zone': timeZone,
      'working_days': workingDays,
      'standard_break_allowance_minutes': standardBreakAllowanceMinutes,
      'break_grace_period_minutes': breakGracePeriodMinutes,
    };
  }
}

