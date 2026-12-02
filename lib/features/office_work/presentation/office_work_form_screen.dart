import '../../home/presentation/duty_header.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_footer.dart';
import '../../auth/providers/auth_provider.dart';
import '../../attendance/providers/attendance_provider.dart';

class OfficeWorkFormScreen extends ConsumerStatefulWidget {
  const OfficeWorkFormScreen({super.key});

  @override
  ConsumerState<OfficeWorkFormScreen> createState() =>
      _OfficeWorkFormScreenState();
}

class _OfficeWorkFormScreenState extends ConsumerState<OfficeWorkFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  bool _isLoading = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    if (!_formKey.currentState!.validate()) return;

    final authState = ref.read(authProvider);
    final employee = authState.employee;
    if (employee == null || _isLoading) return;

    setState(() {
      _isLoading = true;
    });

    final success = await ref
        .read(attendanceProvider.notifier)
        .startOfficeWork(
          employeeId: employee.id,
          officeId: employee.officeId,
          reason: _reasonController.text.trim(),
        );

    if (!mounted) return;
    setState(() {
      _isLoading = false;
    });

    if (success && mounted) {
      context.pushReplacement('/active-office-work');
    } else if (mounted) {
      final err =
          ref.read(attendanceProvider).errorMessage ??
          'Unable to start field work.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const PortalPageBar('Field work'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Info Banner
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.blueOfficialWorkLight,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: AppColors.royalBlue.withOpacity(0.2),
                    ),
                  ),
                  child: const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.business_center_rounded,
                        color: AppColors.royalBlue,
                        size: 24,
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Field work details',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.royalBlue,
                              ),
                            ),
                            SizedBox(height: 4),
                            Text(
                              'Record the assignment for review by your office administrator.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textDark,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Reason Field (Mandatory)
                AppTextField(
                  label: 'Reason for Field Work *',
                  hint:
                      'e.g. Client site inspection, Vendor meeting, Bank task',
                  controller: _reasonController,
                  minLines: 3,
                  maxLines: 6,
                  keyboardType: TextInputType.multiline,
                  validator: (val) {
                    final trimmed = val?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'Reason for Field Work is mandatory and cannot be empty.';
                    }
                    if (trimmed.length > 1000) {
                      return 'Reason must be 1000 characters or fewer.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 36),

                // Large Full-Width START FIELD WORK Button
                AppButton(
                  label: 'START FIELD WORK',
                  icon: Icons.play_arrow_rounded,
                  variant: AppButtonVariant.officeWork,
                  height: 60, // Prominent large button
                  isLoading: _isLoading,
                  onPressed: _handleSubmit,
                ),
                const SizedBox(height: 12),
                const AppFooter(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
