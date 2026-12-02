import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/constants/app_constants.dart';
import '../../../shared/models/employee.dart';
import '../../../shared/widgets/confirmation_dialog.dart';
import '../../../shared/widgets/portal_widgets.dart';
import '../../attendance/providers/attendance_provider.dart';
import '../../auth/providers/auth_provider.dart';
import '../../home/presentation/duty_header.dart';
import '../../reports/providers/reports_provider.dart';

class ProfileScreen extends ConsumerWidget {
  const ProfileScreen({super.key});

  Future<void> _signOut(BuildContext context, WidgetRef ref) async {
    final ok = await ConfirmationDialog.show(
      context: context,
      title: 'Confirm Logout',
      message: 'Sign out of Attendance Tracker by TJB?',
      confirmLabel: 'Sign Out',
      confirmColor: portalRose,
      icon: Icons.logout,
    );
    if (ok != true || !context.mounted) return;
    await ref.read(authProvider.notifier).signOut();
    if (context.mounted) context.go('/login');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final officer = ref.watch(authProvider.select((s) => s.employee));
    if (officer == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return Scaffold(
      backgroundColor: portalSurface,
      body: PortalList(
        onRefresh: () async {
          if (officer.id.isNotEmpty) {
            await ref
                .read(attendanceProvider.notifier)
                .syncTodayFromBackend(officer.id);
          }
          ref.read(reportsProvider.notifier).refresh();
        },
        header: const DutyHeader(
          title: 'Employee Profile',
          overlap: 0,
          extraBottom: 6,
        ),
        children: [
          PortalCard(
            radius: 12,
            minHeight: 222,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _OfficerPhoto(
                      key: ValueKey(officer.id),
                      officer: officer,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Align(
                        alignment: Alignment.topRight,
                        child: PopupMenuButton<String>(
                          tooltip: 'Profile and account options',
                          onSelected: (route) => context.push(route),
                          itemBuilder: (ctx) => const [
                            PopupMenuItem(
                              value: '/forgot-password',
                              child: Text('Change Password'),
                            ),
                            PopupMenuItem(
                              value: '/notifications',
                              child: Text('Announcements'),
                            ),
                            PopupMenuItem(
                              value: '/gps-verification',
                              child: Text('Privacy & GPS Permissions'),
                            ),
                            PopupMenuItem(
                              value: '/settings',
                              child: Text('App Settings'),
                            ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xffd6ebff),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.badge_outlined,
                                  size: 15,
                                  color: portalBlue,
                                ),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    officer.employeeCode,
                                    style: portalType(
                                      14,
                                      color: portalNavy,
                                      weight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.more_vert,
                                  size: 14,
                                  color: portalBlue,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                Text(
                  officer.fullName,
                  style: portalType(16, weight: FontWeight.w700, spacing: -.3),
                ),
                const SizedBox(height: 3),
                Text(
                  officer.designation,
                  style: portalType(
                    16,
                    color: portalBlue,
                    weight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  officer.assignedOffice?.officeName ??
                      AppConstants.fallbackOfficeName,
                  style: portalType(16, color: const Color(0xff42474e)),
                ),
              ],
            ),
          ),
          PortalAction(
            'Edit profile',
            onTap: () => context.push('/edit-profile'),
            icon: Icons.edit_outlined,
            height: 44,
            color: Colors.white,
            gradient: portalGradient,
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SectionTitle(
                'Personal & Contact Details',
                label: '${toBeginningOfSentenceCase(officer.status)} Profile',
                icon: Icons.verified_user_outlined,
              ),
              const SizedBox(height: 8),
              PortalCard(
                radius: 12,
                child: Column(
                  children: [
                    _ContactRow(
                      Icons.calendar_today_outlined,
                      'Date of Birth',
                      officer.dateOfBirth == null
                          ? '—'
                          : DateFormat('dd MMMM yyyy')
                                .format(officer.dateOfBirth!),
                    ),
                    const Divider(height: 24, color: portalLine),
                    _ContactRow(
                      Icons.phone_android_rounded,
                      'Mobile Number',
                      officer.mobileNumber,
                    ),
                    const Divider(height: 24, color: portalLine),
                    _ContactRow(
                      Icons.alternate_email,
                      'Official Email ID',
                      officer.email,
                    ),
                    const Divider(height: 24, color: portalLine),
                    _ContactRow(
                      Icons.location_city_outlined,
                      'Residential Address',
                      officer.residentialAddress ?? '—',
                    ),
                  ],
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: PortalAction(
              'Secure Sign Out',
              icon: Icons.logout_rounded,
              height: 52,
              fill: const Color(0xffba1a1a),
              color: Colors.white,
              fontSize: 16,
              bold: true,
              onTap: () => _signOut(context, ref),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.title, {required this.label, this.icon});
  final String title, label;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title.toUpperCase(),
            style: portalType(
              15,
              color: const Color(0xff73777e),
              weight: FontWeight.w700,
              spacing: .7,
            ),
          ),
        ),
        const SizedBox(width: 8),
        if (icon != null) ...[
          Icon(icon, size: 14, color: portalTeal),
          const SizedBox(width: 4),
        ],
        Flexible(
          flex: 0,
          child: Text(
            label,
            style: portalType(
              icon == null ? 14 : 11,
              color: portalTeal,
              weight: FontWeight.w600,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ContactRow extends StatelessWidget {
  const _ContactRow(this.icon, this.label, this.value);
  final IconData icon;
  final String label, value;
  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      PortalIcon(
        icon,
        size: 32,
        color: portalBlue,
        fill: const Color(0xffd6ebff),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: portalType(11, color: portalMuted)),
            Text(value.isEmpty ? '—' : value, style: portalType(14)),
          ],
        ),
      ),
    ],
  );
}

class _OfficerPhoto extends StatefulWidget {
  const _OfficerPhoto({super.key, required this.officer});
  final Employee officer;
  @override
  State<_OfficerPhoto> createState() => _OfficerPhotoState();
}

class _OfficerPhotoState extends State<_OfficerPhoto> {
  Uint8List? _local;
  bool _busy = false;
  String get _key => 'portal.profile.photo.${widget.officer.id}';

  @override
  void initState() {
    super.initState();
    _restore();
  }

  static const _pendingPhoto = 'portal.profile.pendingPhotoOwner';
  final _picker = ImagePicker();

  Future<void> _restore() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted || _busy) return;
      final raw = prefs.getString(_key);
      if (raw != null && _local == null)
        setState(() => _local = base64Decode(raw));
      if (prefs.getString(_pendingPhoto) == widget.officer.id) {
        final lost = await _picker.retrieveLostData();
        if (!mounted) return;
        final recovered = lost.files?.firstOrNull;
        if (recovered != null) await _save(recovered, prefs);
        await prefs.remove(_pendingPhoto);
      }
    } on Exception {
      // The saved employee photo remains available when a picker result expires.
    }
  }

  Future<void> _save(XFile file, SharedPreferences prefs) async {
    final key = _key;
    final bytes = await file.readAsBytes();
    await prefs.setString(key, base64Encode(bytes));
    if (mounted) setState(() => _local = bytes);
  }

  Future<void> _choose() async {
    if (_busy) return;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (sheet) => SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Profile photo',
                style: portalType(19, weight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              ListTile(
                leading: const PortalIcon(Icons.photo_camera_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.pop(sheet, ImageSource.camera),
              ),
              ListTile(
                leading: const PortalIcon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.pop(sheet, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!mounted) return;
      await prefs.setString(_pendingPhoto, widget.officer.id);
      try {
        final file = await _picker.pickImage(
          source: source,
          maxWidth: 400,
          maxHeight: 400,
          imageQuality: 84,
        );
        if (file != null && mounted) await _save(file, prefs);
      } finally {
        await prefs.remove(_pendingPhoto);
      }
    } catch (_) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not update your photo. Please try again.'),
          ),
        );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.officer.profilePhotoUrl;
    final ImageProvider? picture = _local != null
        ? MemoryImage(_local!)
        : url != null && url.isNotEmpty
        ? NetworkImage(url)
        : null;
    return SizedBox.square(
      dimension: 80,
      child: Stack(
        children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: const Color(0xffd6ebff),
            foregroundImage: picture,
            onForegroundImageError: picture == null
                ? null
                : (error, _) {
                    debugPrint('[ProfileScreen] Photo load failed ($url): $error');
                  },
            child: Text(
              widget.officer.fullName.isEmpty
                  ? '•'
                  : widget.officer.fullName.characters.first,
              style: portalType(28),
            ),
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: Tooltip(
              message: 'Change profile photo',
              child: InkWell(
                onTap: _busy ? null : _choose,
                customBorder: const CircleBorder(),
                child: const CircleAvatar(
                  radius: 14,
                  backgroundColor: portalTeal,
                  child: Icon(
                    Icons.photo_camera_outlined,
                    color: Colors.white,
                    size: 15,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
