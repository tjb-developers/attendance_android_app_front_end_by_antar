import '../../home/presentation/duty_header.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_text_field.dart';
import '../../../shared/widgets/app_footer.dart';
import '../../auth/providers/auth_provider.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({super.key});

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _nameController;
  late TextEditingController _mobileController;
  late TextEditingController _localityController;
  late TextEditingController _cityController;
  late TextEditingController _stateController;
  late TextEditingController _pinController;
  DateTime? _dob;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final employee = ref.read(authProvider).employee;
    final parts = (employee?.residentialAddress ?? '')
        .split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();
    _nameController = TextEditingController(text: employee?.fullName ?? '');
    _mobileController = TextEditingController(
      text: employee?.mobileNumber ?? '',
    );
    _localityController = TextEditingController(
      text: (employee?.locality?.isNotEmpty == true)
          ? employee!.locality!
          : (parts.isNotEmpty ? parts[0] : ''),
    );
    _cityController = TextEditingController(
      text: (employee?.city?.isNotEmpty == true)
          ? employee!.city!
          : (parts.length > 1 ? parts[1] : ''),
    );
    _stateController = TextEditingController(
      text: (employee?.stateName?.isNotEmpty == true)
          ? employee!.stateName!
          : (parts.length > 2 ? parts[2] : ''),
    );
    _pinController = TextEditingController(
      text: (employee?.pinCode?.isNotEmpty == true)
          ? employee!.pinCode!
          : (parts.length > 3 ? parts[3] : ''),
    );
    _dob = employee?.dateOfBirth;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _localityController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _pickDob() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dob ?? DateTime(1995, 1, 1),
      firstDate: DateTime(1960),
      lastDate: DateTime.now().subtract(const Duration(days: 365 * 18)),
    );
    if (picked != null && mounted) {
      setState(() {
        _dob = picked;
      });
    }
  }

  Future<void> _handleSave() async {
    if (!_formKey.currentState!.validate()) return;

    if (_saving) return;
    setState(() => _saving = true);
    try {
      final locality = _localityController.text.trim();
      final city = _cityController.text.trim();
      final stateName = _stateController.text.trim();
      final pinCode = _pinController.text.trim();
      final combinedAddress = [
        locality,
        city,
        stateName,
        pinCode,
      ].where((s) => s.isNotEmpty).join(', ');
      await ref
          .read(authProvider.notifier)
          .updateProfile(
            fullName: _nameController.text.trim(),
            mobileNumber: _mobileController.text.trim(),
            dateOfBirth: _dob,
            address: combinedAddress.isNotEmpty ? combinedAddress : null,
            locality: locality,
            city: city,
            stateName: stateName,
            pinCode: pinCode,
          );
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Your changes could not be saved. Please try again.'),
          ),
        );
      return;
    } finally {
      if (mounted) setState(() => _saving = false);
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profile updated successfully!'),
        backgroundColor: AppColors.greenWorking,
        behavior: SnackBarBehavior.floating,
      ),
    );

    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/profile');
    }
  }

  @override
  Widget build(BuildContext context) {
    final employee = ref.watch(authProvider).employee;
    if (employee == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final officeName =
        employee.assignedOffice?.officeName ?? 'Tripura Jal Board';

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const PortalPageBar('Edit Profile'),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Non-Editable Fields Banner (Section 6 & 19 Rule)
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.softBlue,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: AppColors.royalBlue.withOpacity(0.2),
                    ),
                  ),
                  child: const Row(
                    children: [
                      Icon(
                        Icons.lock_rounded,
                        color: AppColors.royalBlue,
                        size: 20,
                      ),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Employee ID, designation, office assignment, and roles are managed strictly by your office administrator.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textDark,
                            height: 1.3,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Read-Only Fields
                AppTextField(
                  label: 'Employee ID (Read Only)',
                  initialValue: employee.employeeCode,
                  readOnly: true,
                  prefixIcon: Icons.badge_outlined,
                  suffix: const Icon(
                    Icons.lock_outline_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Designation (Read Only)',
                  initialValue: employee.designation,
                  readOnly: true,
                  prefixIcon: Icons.work_outline_rounded,
                  suffix: const Icon(
                    Icons.lock_outline_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Assigned Office (Read Only)',
                  initialValue: officeName,
                  readOnly: true,
                  prefixIcon: Icons.business_rounded,
                  suffix: const Icon(
                    Icons.lock_outline_rounded,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 24),
                const Divider(),
                const SizedBox(height: 16),

                // Editable Fields
                AppTextField(
                  label: 'Full Name *',
                  controller: _nameController,
                  prefixIcon: Icons.person_outline_rounded,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Full name cannot be empty.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Mobile Number *',
                  controller: _mobileController,
                  keyboardType: TextInputType.phone,
                  prefixIcon: Icons.phone_outlined,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                  validator: (val) {
                    final trimmed = val?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'Mobile number cannot be empty.';
                    }
                    if (!RegExp(r'^\d{10}$').hasMatch(trimmed)) {
                      return 'Enter a valid 10-digit mobile number.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                InkWell(
                  onTap: _pickDob,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Date of Birth (Optional)',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _dob != null
                                  ? AppFormatters.dateFormat.format(_dob!)
                                  : 'Select Date of Birth',
                              style: TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: _dob != null
                                    ? AppColors.textDark
                                    : AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                        const Icon(
                          Icons.cake_outlined,
                          color: AppColors.royalBlue,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'Locality *',
                  controller: _localityController,
                  prefixIcon: Icons.home_outlined,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'Locality cannot be empty.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'City *',
                  controller: _cityController,
                  prefixIcon: Icons.location_city_outlined,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'City cannot be empty.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'State *',
                  controller: _stateController,
                  prefixIcon: Icons.map_outlined,
                  validator: (val) {
                    if (val == null || val.trim().isEmpty) {
                      return 'State cannot be empty.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                AppTextField(
                  label: 'PIN Code *',
                  controller: _pinController,
                  keyboardType: TextInputType.number,
                  prefixIcon: Icons.pin_drop_outlined,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(6),
                  ],
                  validator: (val) {
                    final trimmed = val?.trim() ?? '';
                    if (trimmed.isEmpty) {
                      return 'PIN Code cannot be empty.';
                    }
                    if (!RegExp(r'^[1-9]\d{5}$').hasMatch(trimmed)) {
                      return 'Enter a valid 6-digit PIN Code (100000–999999).';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 32),

                // Save Button
                AppButton(
                  label: 'SAVE CHANGES',
                  icon: Icons.save_rounded,
                  onPressed: _handleSave,
                  isLoading: _saving,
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
