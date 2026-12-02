import '../../home/presentation/duty_header.dart';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_colors.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_footer.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _pushNotifications = true;
  bool _breakReminders = true;
  bool _checkoutReminders = true;
  bool _highAccuracyGps = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const PortalPageBar('Settings'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Notifications Section
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Notifications & Reminders',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text(
                      'Push Notifications',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Receive check-in, check-out and duty updates',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: _pushNotifications,
                    activeColor: AppColors.royalBlue,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (val) =>
                        setState(() => _pushNotifications = val),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text(
                      'Break Allowance Alerts',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Notify when standard 60-minute break is reached',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: _breakReminders,
                    activeColor: AppColors.royalBlue,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (val) => setState(() => _breakReminders = val),
                  ),
                  const Divider(),
                  SwitchListTile(
                    title: const Text(
                      'Missing Check Out Alert',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Reminder if session remains active at end of day',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: _checkoutReminders,
                    activeColor: AppColors.royalBlue,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (val) =>
                        setState(() => _checkoutReminders = val),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Location & Geofencing Section
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Location & Attendance Geofence',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    title: const Text(
                      'High Precision GPS Mode',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Uses fine GPS coordinates (target < 30m accuracy)',
                      style: TextStyle(fontSize: 12),
                    ),
                    value: _highAccuracyGps,
                    activeColor: AppColors.royalBlue,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (val) => setState(() => _highAccuracyGps = val),
                  ),
                  const Divider(),
                  ListTile(
                    title: const Text(
                      'View Live GPS Status',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: const Text(
                      'Verify distance and coordinates against office radius',
                      style: TextStyle(fontSize: 12),
                    ),
                    trailing: const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textMuted,
                    ),
                    contentPadding: EdgeInsets.zero,
                    onTap: () => context.push('/gps-verification'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Privacy Explanation Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.divider),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.privacy_tip_outlined,
                        color: AppColors.royalBlue,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Location Privacy Guarantee',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    'Your location is only checked to verify your proximity to your assigned office (100m radius) when you check in, end a break, or during an active shift. GPS tracking stops immediately when you check out.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),

            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.asset(
                  'assets/images/app_logo.png',
                  height: 44,
                  width: 44,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 10),
            const Center(
              child: Text(
                'Attendance Tracker by TJB • Version 1.0.0',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 6),
            const AppFooter(padding: EdgeInsets.zero),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}
