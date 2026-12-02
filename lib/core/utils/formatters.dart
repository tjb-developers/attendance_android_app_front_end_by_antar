import 'package:intl/intl.dart';

class AppFormatters {
  static final DateFormat timeFormat = DateFormat('hh:mm a');
  static final DateFormat timeWithSecondsFormat = DateFormat('hh:mm:ss a');
  static final DateFormat dateFormat = DateFormat('dd MMM yyyy');
  static final DateFormat dayDateFormat = DateFormat('EEEE, dd MMM yyyy');
  static final DateFormat monthYearFormat = DateFormat('MMMM yyyy');
  static final DateFormat shortDateFormat = DateFormat('dd/MM/yyyy');
  static final DateFormat isoDateFormat = DateFormat('yyyy-MM-dd');

  /// Formats duration into digital clock format: HH:mm:ss
  static String formatDigitalClock(Duration duration) {
    final hours = duration.inHours.toString().padLeft(2, '0');
    final minutes = (duration.inMinutes % 60).toString().padLeft(2, '0');
    final seconds = (duration.inSeconds % 60).toString().padLeft(2, '0');
    return '$hours:$minutes:$seconds';
  }

  /// Formats duration into readable hours and minutes: e.g. "8h 30m" or "45m"
  static String formatHoursMinutes(Duration duration) {
    final hours = duration.inHours;
    final minutes = duration.inMinutes % 60;
    if (hours > 0) {
      return '${hours}h ${minutes}m';
    }
    return '${minutes}m';
  }

  /// Formats minutes into hours & minutes
  static String formatMinutes(int totalMinutes) {
    return formatHoursMinutes(Duration(minutes: totalMinutes));
  }

  /// Formats DateTime to "09:00 AM"
  static String formatTime(DateTime? dateTime) {
    if (dateTime == null) return '--:--';
    return timeFormat.format(dateTime.toLocal());
  }

  /// Formats DateTime to "20 Nov 2026"
  static String formatDate(DateTime? dateTime) {
    if (dateTime == null) return '-';
    return dateFormat.format(dateTime.toLocal());
  }

  /// Formats distance in meters to readable format
  static String formatDistance(double meters) {
    if (meters < 1000) {
      return '${meters.round()} m';
    }
    final km = meters / 1000;
    return '${km.toStringAsFixed(1)} km';
  }
}
