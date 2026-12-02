import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shared/models/employee.dart';
import '../../notifications/services/notification_service.dart';
import '../data/auth_repository.dart';

class AuthState {
  final Employee? employee;
  final bool isLoading;
  final String? errorMessage;
  final bool isInitialized;

  const AuthState({
    this.employee,
    this.isLoading = false,
    this.errorMessage,
    this.isInitialized = false,
  });

  bool get isAuthenticated => employee != null;

  AuthState copyWith({
    Employee? employee,
    bool? isLoading,
    String? errorMessage,
    bool? isInitialized,
    bool clearEmployee = false,
  }) {
    return AuthState(
      employee: clearEmployee ? null : (employee ?? this.employee),
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      isInitialized: isInitialized ?? this.isInitialized,
    );
  }
}

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository();
});

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repository;

  AuthNotifier(this._repository) : super(const AuthState()) {
    checkInitialSession();
  }

  Future<void> checkInitialSession() async {
    state = state.copyWith(isLoading: true);
    try {
      final employee = await _repository.getCurrentEmployee();
      if (employee != null && employee.id.isNotEmpty) {
        NotificationService().syncFcmContext(
          employeeId: employee.id,
          officeId: employee.officeId,
        );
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
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final employee = await _repository.signIn(
        email: email,
        password: password,
        rememberMe: rememberMe,
      );
      if (employee.id.isNotEmpty) {
        NotificationService().syncFcmContext(
          employeeId: employee.id,
          officeId: employee.officeId,
        );
      }
      state = state.copyWith(employee: employee, isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: e.toString().replaceAll('Exception: ', ''),
      );
      return false;
    }
  }

  Future<void> signOut() async {
    state = state.copyWith(isLoading: true);
    await NotificationService().clearFcmContext();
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

  Future<void> updateProfile({
    String? fullName,
    String? mobileNumber,
    DateTime? dateOfBirth,
    String? address,
    String? photoUrl,
  }) async {
    if (state.employee == null) return;
    final updated = state.employee!.copyWith(
      fullName: fullName,
      mobileNumber: mobileNumber,
      dateOfBirth: dateOfBirth,
      residentialAddress: address,
      profilePhotoUrl: photoUrl,
    );
    await _repository.saveProfile(updated);
    if (mounted && state.employee?.id == updated.id)
      state = state.copyWith(employee: updated);
  }

  void clearError() {
    state = state.copyWith(errorMessage: null);
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final repo = ref.watch(authRepositoryProvider);
  return AuthNotifier(repo);
});
