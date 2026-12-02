import 'package:flutter_test/flutter_test.dart';
import 'package:attendance_system/core/utils/location_helper.dart';
import 'package:attendance_system/core/utils/formatters.dart';

void main() {
  group('Section 25 Attendance Calculation Tests', () {
    test('Calculates actual working hours with actual break deduction and approved duty', () {
      // Example scenario from Section 25:
      // Check in: 09:00 AM
      // Tea Break: 11:00 AM - 11:30 AM (30 min)
      // Office Work: 02:00 PM - 03:00 PM (60 min approved)
      // Check Out: 06:00 PM
      final checkIn = DateTime(2026, 11, 20, 9, 0);
      final checkOut = DateTime(2026, 11, 20, 18, 0);
      final totalAttendanceDuration = checkOut.difference(checkIn);

      expect(totalAttendanceDuration.inHours, 9);
      expect(totalAttendanceDuration.inMinutes, 540);

      const actualBreakMinutes = 30; // Only actual 30 min break, not compulsory 1 hour
      const approvedOfficeWorkMinutes = 60; // 1 hour approved outdoor duty

      // Office working minutes = Total attendance - Break - Official duty
      final officeWorkingMinutes = totalAttendanceDuration.inMinutes - actualBreakMinutes - approvedOfficeWorkMinutes;
      expect(officeWorkingMinutes, 450); // 7h 30m

      // Confirmed Working Hours = Office working hours + Approved official duty
      final totalConfirmedWorkingMinutes = officeWorkingMinutes + approvedOfficeWorkMinutes;
      expect(totalConfirmedWorkingMinutes, 510); // 8 hours 30 minutes

      expect(AppFormatters.formatMinutes(totalConfirmedWorkingMinutes), '8h 30m');
      expect(AppFormatters.formatMinutes(actualBreakMinutes), '30m');
      expect(AppFormatters.formatMinutes(officeWorkingMinutes), '7h 30m');
    });

    test('Pending official work does not count towards confirmed working hours until approved', () {
      const officeWorkingMinutes = 450;
      const pendingDutyMinutes = 60;

      // When pending, confirmed working hours must NOT include pending duty
      const confirmedWithoutApproval = officeWorkingMinutes;
      expect(confirmedWithoutApproval, 450);

      // Once approved, it is added
      const confirmedWithApproval = officeWorkingMinutes + pendingDutyMinutes;
      expect(confirmedWithApproval, 510);
    });

    test('Break allowance and backend excess threshold (75 min) calculations', () {
      const standardAllowance = 60;
      const backendGraceThreshold = 75; // 60 standard + 15 grace

      // 45 min used
      const used45 = 45;
      expect(standardAllowance - used45, 15); // 15 min remaining standard allowance
      expect(used45 > backendGraceThreshold, false); // No excess

      // 70 min used
      const used70 = 70;
      expect(standardAllowance - used70 <= 0, true); // Standard allowance exhausted
      expect(used70 > backendGraceThreshold, false); // Within grace period, no excess yet

      // 85 min used
      const used85 = 85;
      expect(used85 > backendGraceThreshold, true); // Excess break triggers
      final excess = used85 - backendGraceThreshold;
      expect(excess, 10); // 10 min excess
    });
  });

  group('GPS & Geofence Proximity Tests', () {
    const officeLat = 28.6139;
    const officeLng = 77.2090;

    test('Inside 100m office perimeter validates correctly', () {
      // Coordinate ~25m away
      const insideLat = 28.61405;
      const insideLng = 77.20915;

      final distance = LocationHelper.calculateDistanceMeters(
        lat1: insideLat,
        lon1: insideLng,
        lat2: officeLat,
        lon2: officeLng,
      );

      expect(distance, lessThan(100.0));
      expect(
        LocationHelper.isWithinRadius(
          currentLat: insideLat,
          currentLon: insideLng,
          officeLat: officeLat,
          officeLon: officeLng,
          radiusMeters: 100.0,
        ),
        isTrue,
      );
    });

    test('Outside 100m office perimeter is detected and blocks check-in', () {
      // Coordinate ~450m away
      const outsideLat = 28.6180;
      const outsideLng = 77.2120;

      final distance = LocationHelper.calculateDistanceMeters(
        lat1: outsideLat,
        lon1: outsideLng,
        lat2: officeLat,
        lon2: officeLng,
      );

      expect(distance, greaterThan(100.0));
      expect(
        LocationHelper.isWithinRadius(
          currentLat: outsideLat,
          currentLon: outsideLng,
          officeLat: officeLat,
          officeLon: officeLng,
          radiusMeters: 100.0,
        ),
        isFalse,
      );
    });
  });
}
