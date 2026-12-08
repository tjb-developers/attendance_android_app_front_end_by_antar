import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http_parser/http_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/models/employee.dart';
import '../../../shared/models/office.dart';

class EmailVerificationRequiredException implements Exception {
  final String message;
  final String email;

  EmailVerificationRequiredException(this.message, {required this.email});

  @override
  String toString() => message;
}

class AuthRepository {
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  bool _isEmailVerificationError(String message, dynamic response) {
    final lower = message.toLowerCase();
    if (lower.contains('email verification required') ||
        lower.contains('verify your email')) {
      return true;
    }
    if (response is Map) {
      if (response['requires_verification'] == true ||
          response['email_verification_required'] == true ||
          response['otp_required'] == true) {
        return true;
      }
    }
    return false;
  }

  Employee _parseAndValidateEmployee(Map<String, dynamic> userData) {
    Office? office;
    if (userData['assignedOffice'] is Map<String, dynamic>) {
      office = Office.fromJson(
        userData['assignedOffice'] as Map<String, dynamic>,
      );
    } else if (userData['office'] is Map<String, dynamic>) {
      office = Office.fromJson(userData['office'] as Map<String, dynamic>);
    } else if (userData['assigned_offices'] is List &&
        (userData['assigned_offices'] as List).isNotEmpty &&
        (userData['assigned_offices'] as List).first is Map<String, dynamic>) {
      office = Office.fromJson(
        (userData['assigned_offices'] as List).first as Map<String, dynamic>,
      );
    } else if (userData['assigned_office_name'] != null) {
      office = Office(
        id: (userData['office_id'] ?? '').toString(),
        officeName: userData['assigned_office_name'].toString(),
        address: '',
        latitude: AppConstants.fallbackOfficeLat,
        longitude: AppConstants.fallbackOfficeLng,
      );
    }

    final employee = Employee.fromJson(userData, office: office);
    debugPrint(
      '[AuthRepository] Employee=${employee.email}, emp_photo_url=${employee.profilePhotoUrl}',
    );

    if (employee.status.toLowerCase() != 'active') {
      throw ApiException(
        'Account is inactive or not provisioned',
        statusCode: 403,
      );
    }
    if (employee.role.toLowerCase() != 'employee') {
      throw ApiException(
        'Access denied: Only employee accounts can sign in.',
        statusCode: 403,
      );
    }
    return employee;
  }

  /// Sign in with email and password using POST /api/v1/auth/login
  Future<Employee> signIn({
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    if (!ApiConfig.isConfigured) {
      throw ApiException(
        'Backend API URL (API_BASE_URL) is not configured.',
        statusCode: 400,
      );
    }

    final trimmedEmail = email.trim();
    dynamic response;
    try {
      response = await ApiClient().post(
        '/auth/login',
        body: {'email': trimmedEmail, 'password': password},
      );
    } on ApiException catch (e) {
      if (_isEmailVerificationError(e.message, e.response)) {
        throw EmailVerificationRequiredException(
          e.message,
          email: trimmedEmail,
        );
      }
      rethrow;
    }

    if (response is! Map) {
      throw ApiException('Invalid server response', statusCode: 500);
    }
    if (response['success'] == false) {
      final msg =
          (response['message'] ?? response['error'] ?? 'Login failed').toString();
      if (_isEmailVerificationError(msg, response)) {
        throw EmailVerificationRequiredException(msg, email: trimmedEmail);
      }
      throw ApiException(msg, statusCode: 400, response: response);
    }

    return _completeLoginFromResponse(
      response,
      email: trimmedEmail,
      password: password,
      rememberMe: rememberMe,
    );
  }

  /// Verify login/email OTP via POST /api/v1/auth/verify-otp and complete sign-in
  Future<Employee> verifyEmailOtp({
    required String email,
    required String password,
    required String otp,
    required bool rememberMe,
  }) async {
    if (!ApiConfig.isConfigured) {
      throw ApiException(
        'Backend API URL (API_BASE_URL) is not configured.',
        statusCode: 400,
      );
    }

    final trimmedEmail = email.trim();
    final result = await ApiClient().post(
      '/auth/verify-otp',
      body: {'email': trimmedEmail, 'otp': otp.trim()},
    );

    if (result is Map &&
        (result['token'] ?? result['accessToken'] ?? result['jwt']) != null &&
        (result['user'] ?? result['data'] ?? result['employee']) is Map<String, dynamic>) {
      return _completeLoginFromResponse(
        result,
        email: trimmedEmail,
        password: password,
        rememberMe: rememberMe,
      );
    }

    // If /auth/verify-otp only marks the email verified without returning a session token,
    // immediately sign in to obtain the JWT and employee profile.
    return signIn(
      email: trimmedEmail,
      password: password,
      rememberMe: rememberMe,
    );
  }

  Future<Employee> _completeLoginFromResponse(
    Map response, {
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    final token = (response['token'] ?? response['accessToken'] ?? response['jwt'])
        ?.toString();
    if (token == null || token.isEmpty) {
      throw ApiException(
        'Authentication token missing from server response.',
        statusCode: 500,
      );
    }

    final userData = response['user'] ?? response['data'] ?? response['employee'];
    if (userData is! Map<String, dynamic>) {
      throw ApiException(
        'Employee profile missing from server response.',
        statusCode: 500,
      );
    }

    final employee = _parseAndValidateEmployee(userData);
    await ApiClient().saveAuthToken(token);
    await _cacheUser(userData);
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        'portal.notifications.last_seen_at.${employee.id}',
        DateTime.now().toUtc().toIso8601String(),
      );
    } catch (_) {}

    if (rememberMe) {
      await _secureStorage.write(
        key: AppConstants.keyRememberMe,
        value: 'true',
      );
      await _secureStorage.write(
        key: AppConstants.keySavedEmail,
        value: email,
      );
      await _secureStorage.write(
        key: AppConstants.keySavedPassword,
        value: password,
      );
    } else {
      await _secureStorage.delete(key: AppConstants.keyRememberMe);
      await _secureStorage.delete(key: AppConstants.keySavedEmail);
      await _secureStorage.delete(key: AppConstants.keySavedPassword);
    }

    return employee;
  }

  Future<Employee> saveProfile(Employee employee) async {
    if (!ApiConfig.isConfigured) {
      throw ApiException(
        'Backend API URL (API_BASE_URL) is not configured.',
        statusCode: 400,
      );
    }
    final dobStr = employee.dateOfBirth?.toIso8601String().split('T').first;
    final fields = <String, dynamic>{
      'full_name': employee.fullName,
      'emp_name': employee.fullName,
      'mobile_number': employee.mobileNumber,
      'emp_phone': employee.mobileNumber,
      if (dobStr != null) ...{
        'date_of_birth': dobStr,
        'emp_DOB': dobStr,
      },
      if ((employee.locality ?? '').trim().isNotEmpty)
        'emp_locality': employee.locality!.trim(),
      if ((employee.city ?? '').trim().isNotEmpty)
        'emp_city': employee.city!.trim(),
      if ((employee.stateName ?? '').trim().isNotEmpty)
        'emp_state': employee.stateName!.trim(),
      if ((employee.pinCode ?? '').trim().isNotEmpty)
        'emp_pin':
            int.tryParse(employee.pinCode!.trim()) ?? employee.pinCode!.trim(),
    };
    final result = await ApiClient().put(
      '/employees/${employee.id}',
      body: fields,
    );
    if (result is Map) {
      final userData = result['employee'] ?? result['user'] ?? result['data'];
      if (userData is Map<String, dynamic>) {
        await _cacheUser(userData);
        return _parseAndValidateEmployee(userData);
      }
    }
    try {
      final refreshed = await getCurrentEmployee();
      if (refreshed != null) return refreshed;
    } catch (_) {}
    return employee;
  }

  /// Upload profile photo via multipart/form-data to PUT /api/v1/employees/:id
  Future<Employee> uploadProfilePhoto({
    required Employee employee,
    required Uint8List bytes,
    String filename = 'profile_photo.png',
    String mimeSubtype = 'png',
  }) async {
    if (!ApiConfig.isConfigured) {
      throw ApiException(
        'Backend API URL (API_BASE_URL) is not configured.',
        statusCode: 400,
      );
    }
    final result = await ApiClient().putMultipart(
      '/employees/${employee.id}',
      fileField: 'photo',
      fileBytes: bytes,
      filename: filename,
      contentType: MediaType('image', mimeSubtype),
    );
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('portal.profile.photo.${employee.id}');
    } catch (_) {}
    if (result is Map) {
      final userData = result['employee'] ?? result['user'] ?? result['data'];
      if (userData is Map<String, dynamic>) {
        await _cacheUser(userData);
        return _parseAndValidateEmployee(userData);
      }
    }
    final refreshed = await getCurrentEmployee();
    if (refreshed != null) return refreshed;
    return employee;
  }

  /// Sends password reset OTP email
  Future<void> sendPasswordResetEmail(String email) async {
    if (!ApiConfig.isConfigured) {
      throw ApiException(
        'Backend API URL (API_BASE_URL) is not configured.',
        statusCode: 400,
      );
    }
    await ApiClient().post(
      '/auth/forgot-password',
      body: {'email': email.trim()},
    );
  }

  /// Verifies the password reset OTP and returns optional reset_token
  Future<String?> verifyPasswordResetOtp({
    required String email,
    required String otp,
  }) async {
    if (!ApiConfig.isConfigured) {
      throw ApiException(
        'Backend API URL (API_BASE_URL) is not configured.',
        statusCode: 400,
      );
    }
    final result = await ApiClient().post(
      '/auth/forgot-password/verify-otp',
      body: {'email': email.trim(), 'otp': otp.trim()},
    );
    if (result is Map) {
      return result['reset_token']?.toString();
    }
    return null;
  }

  /// Resets the password after OTP verification
  Future<void> resetPasswordWithOtp({
    required String email,
    required String newPassword,
    String? otp,
    String? resetToken,
  }) async {
    if (!ApiConfig.isConfigured) {
      throw ApiException(
        'Backend API URL (API_BASE_URL) is not configured.',
        statusCode: 400,
      );
    }
    await ApiClient().post(
      '/auth/reset-password',
      body: {
        'email': email.trim(),
        'new_password': newPassword,
        if (resetToken != null && resetToken.isNotEmpty)
          'reset_token': resetToken,
        if (otp != null && otp.trim().isNotEmpty) 'otp': otp.trim(),
      },
    );
  }

  static const String _keyCachedUser = 'attendance_sys_cached_user';

  Future<void> _cacheUser(Map<String, dynamic> userData) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_keyCachedUser, jsonEncode(userData));
    } catch (_) {}
  }

  Future<Employee?> _readCachedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_keyCachedUser);
      if (raw == null || raw.isEmpty) return null;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return _parseAndValidateEmployee(decoded);
      }
    } catch (_) {}
    return null;
  }

  Future<void> _clearCachedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_keyCachedUser);
    } catch (_) {}
  }

  /// Restore active session on launch using GET /api/v1/auth/me (with cached fallback on network error)
  Future<Employee?> getCurrentEmployee() async {
    if (!ApiConfig.isConfigured) return null;

    final token = await ApiClient().getAuthToken();
    if (token == null || token.isEmpty) return null;

    try {
      final response = await ApiClient().get('/auth/me');
      if (response is Map) {
        final rawUser = response['user'] ?? response['data'] ?? response;
        if (rawUser is Map<String, dynamic>) {
          final employee = _parseAndValidateEmployee(rawUser);
          await _cacheUser(rawUser);
          return employee;
        }
      }
      await ApiClient().clearAuthToken();
      await _clearCachedUser();
      return null;
    } on ApiException catch (e) {
      debugPrint('[AuthRepository] Session restore API error: $e');
      if (e.statusCode == 401 || e.statusCode == 403) {
        await ApiClient().clearAuthToken();
        await _clearCachedUser();
        return null;
      }
      return _readCachedUser();
    } catch (e) {
      debugPrint('[AuthRepository] Session restore network fallback: $e');
      return _readCachedUser();
    }
  }

  /// Silently re-authenticate using remembered credentials when the 1-hour JWT expires.
  Future<bool> refreshSessionFromSavedCredentials() async {
    if (!ApiConfig.isConfigured) return false;
    try {
      final remember = await _secureStorage
          .read(key: AppConstants.keyRememberMe)
          .timeout(const Duration(seconds: 3));
      if (remember != 'true') return false;
      final savedEmail = await _secureStorage
          .read(key: AppConstants.keySavedEmail)
          .timeout(const Duration(seconds: 3));
      final savedPassword = await _secureStorage
          .read(key: AppConstants.keySavedPassword)
          .timeout(const Duration(seconds: 3));
      if (savedEmail == null ||
          savedEmail.isEmpty ||
          savedPassword == null ||
          savedPassword.isEmpty) {
        return false;
      }
      await signIn(
        email: savedEmail,
        password: savedPassword,
        rememberMe: true,
      );
      debugPrint('[AuthRepository] Silently refreshed expired JWT session.');
      return true;
    } catch (e) {
      debugPrint('[AuthRepository] Silent JWT refresh failed: $e');
      return false;
    }
  }

  /// Sign out
  Future<void> signOut() async {
    try {
      if (ApiConfig.isConfigured) {
        await ApiClient().post('/auth/logout');
      }
    } catch (e) {
      debugPrint('[AuthRepository] Sign out notice: $e');
    }
    await ApiClient().clearAuthToken();
    await _clearCachedUser();
  }

  /// Read saved email
  Future<String?> getSavedEmail() async {
    final saved = await _secureStorage.read(key: AppConstants.keySavedEmail);
    if (saved == 'alexander.wright@company.com') {
      await _secureStorage.delete(key: AppConstants.keySavedEmail);
      await _secureStorage.delete(key: AppConstants.keySavedPassword);
      await _secureStorage.delete(key: AppConstants.keyRememberMe);
      return null;
    }
    return saved;
  }

  /// Read saved password
  Future<String?> getSavedPassword() async {
    return _secureStorage.read(key: AppConstants.keySavedPassword);
  }

  /// Clear saved preferences
  Future<void> clearSavedSession() async {
    await ApiClient().clearAuthToken();
    await _clearCachedUser();
    await _secureStorage.delete(key: AppConstants.keyRememberMe);
    await _secureStorage.delete(key: AppConstants.keySavedEmail);
    await _secureStorage.delete(key: AppConstants.keySavedPassword);
  }
}
