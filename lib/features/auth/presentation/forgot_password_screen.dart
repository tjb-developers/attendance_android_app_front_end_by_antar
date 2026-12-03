import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_typography.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_footer.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../home/presentation/duty_header.dart';
import '../providers/auth_provider.dart';

enum _ResetStep { enterEmail, verifyOtp, newPassword }

class ForgotPasswordScreen extends ConsumerStatefulWidget {
  const ForgotPasswordScreen({super.key});

  @override
  ConsumerState<ForgotPasswordScreen> createState() =>
      _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends ConsumerState<ForgotPasswordScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailController = TextEditingController();
  final _otpController = TextEditingController();
  final _passwordController = TextEditingController();
  final _confirmPasswordController = TextEditingController();

  _ResetStep _step = _ResetStep.enterEmail;
  String? _resetToken;

  @override
  void dispose() {
    _emailController.dispose();
    _otpController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (!_formKey.currentState!.validate()) return;
    final success = await ref
        .read(authProvider.notifier)
        .forgotPassword(_emailController.text.trim());
    if (!mounted) return;
    if (success) {
      setState(() => _step = _ResetStep.verifyOtp);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('OTP sent to ${_emailController.text.trim()}'),
        ),
      );
    }
  }

  Future<void> _resendOtp() async {
    final success = await ref
        .read(authProvider.notifier)
        .forgotPassword(_emailController.text.trim());
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('OTP resent to ${_emailController.text.trim()}'),
        ),
      );
    }
  }

  Future<void> _verifyOtp() async {
    if (!_formKey.currentState!.validate()) return;
    final res = await ref.read(authProvider.notifier).verifyResetOtp(
          email: _emailController.text.trim(),
          otp: _otpController.text.trim(),
        );
    if (!mounted) return;
    if (res.verified) {
      setState(() {
        _resetToken = res.resetToken;
        _step = _ResetStep.newPassword;
      });
    }
  }

  Future<void> _changePassword() async {
    if (!_formKey.currentState!.validate()) return;
    final success = await ref.read(authProvider.notifier).resetPassword(
          email: _emailController.text.trim(),
          newPassword: _passwordController.text,
          otp: _otpController.text.trim(),
          resetToken: _resetToken,
        );
    if (!mounted) return;
    if (success) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password changed successfully. Please sign in.'),
        ),
      );
      context.pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const PortalPageBar('Reset Password', showAnnouncements: false),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SizedBox(height: 12),
                Text(
                  switch (_step) {
                    _ResetStep.enterEmail => 'Forgot Your Password?',
                    _ResetStep.verifyOtp => 'Verify OTP',
                    _ResetStep.newPassword => 'Set New Password',
                  },
                  style: AppTypography.displayMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  switch (_step) {
                    _ResetStep.enterEmail =>
                      'Enter your registered employee email address to receive a verification OTP.',
                    _ResetStep.verifyOtp =>
                      'Enter the OTP sent to ${_emailController.text.trim()} to verify your identity.',
                    _ResetStep.newPassword =>
                      'OTP verified for ${_emailController.text.trim()}. Enter and confirm your new password.',
                  },
                  style: AppTypography.bodyMedium,
                ),
                const SizedBox(height: 28),
                if (_step == _ResetStep.enterEmail) ...[
                  AppTextField(
                    label: 'Email Address',
                    hint: 'name@gmail.com',
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    prefixIcon: Icons.email_outlined,
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Please enter your registered email';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  AppButton(
                    label: 'Send OTP',
                    isLoading: authState.isLoading,
                    onPressed: _sendOtp,
                  ),
                ] else if (_step == _ResetStep.verifyOtp) ...[
                  AppTextField(
                    label: 'One-Time Password (OTP)',
                    hint: 'Enter 6-digit OTP',
                    controller: _otpController,
                    keyboardType: TextInputType.number,
                    prefixIcon: Icons.pin_outlined,
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'Please enter the OTP';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      TextButton(
                        onPressed: authState.isLoading
                            ? null
                            : () => setState(() {
                                  _otpController.clear();
                                  _step = _ResetStep.enterEmail;
                                }),
                        child: const Text('Change email'),
                      ),
                      TextButton(
                        onPressed: authState.isLoading ? null : _resendOtp,
                        child: const Text('Resend OTP'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  AppButton(
                    label: 'Verify OTP',
                    isLoading: authState.isLoading,
                    onPressed: _verifyOtp,
                  ),
                ] else ...[
                  AppTextField(
                    label: 'New Password',
                    hint: 'Enter new password',
                    controller: _passwordController,
                    isPassword: true,
                    prefixIcon: Icons.lock_outline_rounded,
                    validator: (val) {
                      if (val == null || val.length < 6) {
                        return 'Password must be at least 6 characters';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 16),
                  AppTextField(
                    label: 'Confirm Password',
                    hint: 'Re-enter new password',
                    controller: _confirmPasswordController,
                    isPassword: true,
                    prefixIcon: Icons.lock_reset_rounded,
                    validator: (val) {
                      if (val == null || val.isEmpty) {
                        return 'Please confirm your new password';
                      }
                      if (val != _passwordController.text) {
                        return 'Passwords do not match';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 24),
                  AppButton(
                    label: 'Change Password',
                    isLoading: authState.isLoading,
                    onPressed: _changePassword,
                  ),
                ],
                if (authState.errorMessage != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.redLight,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      authState.errorMessage!,
                      style: AppTypography.bodySmall.copyWith(
                        color: AppColors.redAbsent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                const AppFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
