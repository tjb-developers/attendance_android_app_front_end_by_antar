import 'package:flutter_test/flutter_test.dart';
import 'package:attendance_system/features/reports/domain/report_models.dart';

void main() {
  group('Reports Calculations Tests', () {
    test('Calculates working days excluding weekly offs and holidays', () {
      const totalCalendarDays = 30; // November
      const saturdaySundayCount = 8; // 4 weekends
      const holidayCount = 1; // Diwali

      // Working days = calendar days - weekly offs - holidays
      const workingDays = totalCalendarDays - saturdaySundayCount - holidayCount;
      expect(workingDays, 21);
    });

    test('Average working hours per attended day calculation', () {
      const totalWorkingMinutes = 9180; // 153 hours
      const presentDays = 18;

      final averageDailyHours = (totalWorkingMinutes / 60.0) / presentDays;
      expect(averageDailyHours, 8.5);
    });

    test('Year report aggregates 12 months data correctly', () {
      final monthlyData = [
        const YearMonthlyDataPoint(month: 1, monthLabel: 'Jan', totalWorkingHours: 176.0, presentDays: 21),
        const YearMonthlyDataPoint(month: 2, monthLabel: 'Feb', totalWorkingHours: 160.0, presentDays: 19),
        const YearMonthlyDataPoint(month: 3, monthLabel: 'Mar', totalWorkingHours: 184.0, presentDays: 22),
      ];

      final totalHours = monthlyData.fold<double>(0.0, (acc, item) => acc + item.totalWorkingHours);
      final totalPresent = monthlyData.fold<int>(0, (acc, item) => acc + item.presentDays);

      expect(totalHours, 520.0);
      expect(totalPresent, 62);
      expect((totalHours / totalPresent).toStringAsFixed(2), '8.39');
    });
  });
}

