class AppConstants {
  static const String appName = 'Attendance Tracker by TJB';

  // Geofence & Location
  static const double defaultOfficeRadiusMeters = 100.0;
  static const double targetLocationAccuracyMeters = 30.0;
  static const int geofenceExitConfirmationSeconds = 90;
  static const int geofenceEntryConfirmationSeconds = 60;

  // Break policy (Backend enforces 15-min grace, UI strictly shows 60m allowance only)
  static const int dailyStandardBreakAllowanceMinutes = 60;
  static const int backendGracePeriodMinutes = 15; // BACKEND ONLY - NEVER SHOW IN EMPLOYEE UI
  static const int backendExcessBreakThresholdMinutes = 75; // BACKEND ONLY

  // Default Office Location for Tripura Jal Board (Sakuntala Rd, Sadar, Agartala, Tripura 799001)
  // Plus code: R7MJ+664
  static const double fallbackOfficeLat = 23.833052;
  static const double fallbackOfficeLng = 91.280594;
  static const String fallbackOfficeName = 'Tripura Jal Board';
  static const String fallbackOfficeAddress = 'Sakuntala Rd, Sadar, Agartala, Tripura 799001';
  static const String fallbackPlusCode = 'R7MJ+664';

  // Storage Keys
  static const String keyAuthToken = 'attendance_sys_auth_token';
  static const String keyUserRole = 'attendance_sys_user_role';
  static const String keyRememberMe = 'attendance_sys_remember_me';
  static const String keySavedEmail = 'attendance_sys_saved_email';
  static const String keySavedPassword = 'attendance_sys_saved_password';
  static const String keyActiveSession = 'attendance_sys_active_session';
}

