import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/network/api_client.dart';
import '../../../shared/models/employee.dart';
import '../../../shared/models/office.dart';

class AuthRepository {
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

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

    final response = await ApiClient().post(
      '/auth/login',
      body: {'email': email.trim(), 'password': password},
    );

    if (response is! Map) {
      throw ApiException('Invalid server response', statusCode: 500);
    }
    if (response['success'] == false) {
      throw ApiException(
        (response['message'] ?? response['error'] ?? 'Login failed').toString(),
        statusCode: 400,
      );
    }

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

    if (rememberMe) {
      await _secureStorage.write(
        key: AppConstants.keyRememberMe,
        value: 'true',
      );
      await _secureStorage.write(
        key: AppConstants.keySavedEmail,
        value: email.trim(),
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

  Future<void> saveProfile(Employee employee) async {
    if (!ApiConfig.isConfigured) {
      throw ApiException(
        'Backend API URL (API_BASE_URL) is not configured.',
        statusCode: 400,
      );
    }
    final fields = {
      'emp_name': employee.fullName,
      'emp_phone': employee.mobileNumber,
      'date_of_birth': employee.dateOfBirth?.toIso8601String().split('T').first,
      'residential_address': employee.residentialAddress,
    };
    await ApiClient().put('/auth/profile', body: fields);
  }

  /// Sends password reset email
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
