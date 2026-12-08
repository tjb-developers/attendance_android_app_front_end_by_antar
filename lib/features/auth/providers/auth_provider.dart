import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../shared/models/employee.dart';
import '../../notifications/services/notification_background_sync.dart';
import '../data/auth_repository.dart';

class AuthState {
  final Employee? employee;
  final bool isLoading;
  final String? errorMessage;
  final bool isInitialized;
  final bool emailVerificationRequired;
  final String? verificationEmail;

  const AuthState({
    this.employee,
    this.isLoading = false,
    this.errorMessage,
    this.isInitialized = false,
    this.emailVerificationRequired = false,
    this.verificationEmail,
  });

  bool get isAuthenticated => employee != null;

  AuthState copyWith({
    Employee? employee,
    bool? isLoading,
    String? errorMessage,
    bool? isInitialized,
    bool? emailVerificationRequired,
    String? verificationEmail,
    bool clearEmployee = false,
    bool clearVerification = false,
  }) {
    return AuthState(
      employee: clearEmployee ? null : (employee ?? this.employee),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      isInitialized: isInitialized ?? this.isInitialized,
      emailVerificationRequired: clearVerification
          ? false
          : (emailVerificationRequired ?? this.emailVerificationRequired),
      verificationEmail: clearVerification
          ? null
          : (verificationEmail ?? this.verificationEmail),
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repository;

  AuthNotifier(this._repository) : super(const AuthState()) {
    ApiClient().configureAuthHandlers(
      onUnauthorizedRefresh: _repository.refreshSessionFromSavedCredentials,
      onSessionExpired: handleSessionExpired,
    );
    checkInitialSession();
  }

  Future<void> handleSessionExpired() async {
    await NotificationBackgroundSync.cancel();
    await ApiClient().clearAuthToken();
    if (!mounted) return;
    if (state.employee != null) {
      state = const AuthState(
        isInitialized: true,
        errorMessage: 'Session expired. Please sign in again.',
      );
    }
  }

  Future<void> checkInitialSession() async {
    state = state.copyWith(isLoading: true);
    try {
      final employee = await _repository.getCurrentEmployee();
      if (employee != null && employee.id.isNotEmpty) {
        NotificationBackgroundSync.schedule();
      }
      state = state.copyWith(
        employee: employee,
        isLoading: false,
        isInitialized: true,
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        isInitialized: true,
        errorMessage: e.toString(),
      );
    }
  }

  Future<bool> signIn({
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      clearVerification: true,
    );
    try {
      final employee = await _repository.signIn(
        email: email,
        password: password,
        rememberMe: rememberMe,
      );
      if (employee.id.isNotEmpty) {
        NotificationBackgroundSync.schedule();
      }
      state = state.copyWith(
        employee: employee,
        isLoading: false,
        clearVerification: true,
      );
      return true;
    } on EmailVerificationRequiredException catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: null,
        emailVerificationRequired: true,
        verificationEmail: e.email,
      );
      return false;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  void clearVerificationPrompt() {
    state = state.copyWith(clearVerification: true);
  }

  Future<String?> verifyEmailAndSignIn({
    required String email,
    required String password,
    required String otp,
    required bool rememberMe,
  }) async {
    try {
      final employee = await _repository.verifyEmailOtp(
        email: email,
        password: password,
        otp: otp,
        rememberMe: rememberMe,
      );
      if (employee.id.isNotEmpty) {
        NotificationBackgroundSync.schedule();
      }
      state = state.copyWith(
        employee: employee,
        isLoading: false,
        errorMessage: null,
        clearVerification: true,
      );
      return null;
    } catch (e) {
      return e.toString().replaceAll('Exception: ', '');
    }
  }

  Future<String?> resendVerificationOtp({
    required String email,
    required String password,
    required bool rememberMe,
  }) async {
    try {
      await _repository.signIn(
        email: email,
        password: password,
        rememberMe: rememberMe,
      );
      return null;
    } on EmailVerificationRequiredException {
      return null;
    } catch (e) {
      return e.toString().replaceAll('Exception: ', '');
    }
  }

  Future<void> signOut() async {
    state = state.copyWith(isLoading: true);
    await NotificationBackgroundSync.cancel();
    await _repository.signOut();
    state = const AuthState(isInitialized: true);
  }

  Future<bool> forgotPassword(String email) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repository.sendPasswordResetEmail(email);
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  Future<({bool verified, String? resetToken})> verifyResetOtp({
    required String email,
    required String otp,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final resetToken = await _repository.verifyPasswordResetOtp(
        email: email,
        otp: otp,
      );
      state = state.copyWith(isLoading: false);
      return (verified: true, resetToken: resetToken);
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return (verified: false, resetToken: null);
    }
  }

  Future<bool> resetPassword({
    required String email,
    required String newPassword,
    String? otp,
    String? resetToken,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repository.resetPasswordWithOtp(
        email: email,
        newPassword: newPassword,
        otp: otp,
        resetToken: resetToken,
      );
      state = state.copyWith(isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  Future<void> updateProfile({
    String? fullName,
    String? mobileNumber,
    DateTime? dateOfBirth,
    String? address,
    String? locality,
    String? city,
    String? stateName,
    String? pinCode,
    String? photoUrl,
  }) async {
    if (state.employee == null) return;
    final updated = state.employee!.copyWith(
      fullName: fullName,
      mobileNumber: mobileNumber,
      dateOfBirth: dateOfBirth,
      residentialAddress: address,
      locality: locality,
      city: city,
      stateName: stateName,
      pinCode: pinCode,
      profilePhotoUrl: photoUrl,
    );
    final saved = await _repository.saveProfile(updated);
    if (mounted && state.employee?.id == saved.id) {
      state = state.copyWith(employee: saved);
    }
  }

  Future<void> uploadProfilePhoto({
    required Uint8List bytes,
    String filename = 'profile_photo.png',
    String mimeSubtype = 'png',
  }) async {
    final current = state.employee;
    if (current == null) return;
    final saved = await _repository.uploadProfilePhoto(
      employee: current,
      bytes: bytes,
      filename: filename,
      mimeSubtype: mimeSubtype,
    );
    if (mounted && state.employee?.id == saved.id) {
      state = state.copyWith(employee: saved);
    }
  }

  void clearError() {
    state = state.copyWith(errorMessage: null);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  return AuthNotifier(repo);
});
