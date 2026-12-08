import 'dart:typed_data';

import 'package:crop_your_image/crop_your_image.dart';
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
                      Icons.work_history_outlined,
                      'Date of Joining',
                      officer.dateOfJoining == null
                          ? '—'
                          : DateFormat('dd MMMM yyyy')
                                .format(officer.dateOfJoining!),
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

class _OfficerPhoto extends ConsumerStatefulWidget {
  const _OfficerPhoto({super.key, required this.officer});
  final Employee officer;
  @override
  ConsumerState<_OfficerPhoto> createState() => _OfficerPhotoState();
}

class _OfficerPhotoState extends ConsumerState<_OfficerPhoto> {
  bool _busy = false;
  static const _pendingPhoto = 'portal.profile.pendingPhotoOwner';
  final _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    _cleanupAndRecoverLost();
  }

  Future<void> _cleanupAndRecoverLost() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Remove any legacy locally cached photo so live backend URL is always used.
      await prefs.remove('portal.profile.photo.${widget.officer.id}');
      if (prefs.getString(_pendingPhoto) == widget.officer.id) {
        final lost = await _picker.retrieveLostData();
        await prefs.remove(_pendingPhoto);
        if (!mounted) return;
        final recovered = lost.files?.firstOrNull;
        if (recovered != null) {
          final bytes = await recovered.readAsBytes();
          if (mounted) await _openCropAndUpload(bytes);
        }
      }
    } on Exception {
      // Ignore recovery issues if picker state expired.
    }
  }

  Future<void> _openCropAndUpload(Uint8List originalBytes) async {
    final previousUrl = widget.officer.profilePhotoUrl;
    final uploaded = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _PhotoCropUploadDialog(
        originalBytes: originalBytes,
        onUpload: (croppedBytes) => ref
            .read(authProvider.notifier)
            .uploadProfilePhoto(
              bytes: croppedBytes,
              filename: 'profile_${widget.officer.id}.png',
              mimeSubtype: 'png',
            ),
      ),
    );
    if (uploaded == true && mounted) {
      if (previousUrl != null && previousUrl.isNotEmpty) {
        PaintingBinding.instance.imageCache.evict(NetworkImage(previousUrl));
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Profile photo uploaded successfully!'),
        ),
      );
    }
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
                subtitle: const Text('Capture using camera'),
                onTap: () => Navigator.pop(sheet, ImageSource.camera),
              ),
              ListTile(
                leading: const PortalIcon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                subtitle: const Text('Select photo to crop and upload'),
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
      XFile? file;
      try {
        file = await _picker.pickImage(
          source: source,
          maxWidth: 1024,
          maxHeight: 1024,
          imageQuality: 90,
        );
      } finally {
        await prefs.remove(_pendingPhoto);
      }
      if (file != null && mounted) {
        final bytes = await file.readAsBytes();
        if (mounted) await _openCropAndUpload(bytes);
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not open photo picker. Please try again.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final url = widget.officer.profilePhotoUrl;
    final ImageProvider? picture =
        (url != null && url.isNotEmpty) ? NetworkImage(url) : null;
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

class _PhotoCropUploadDialog extends StatefulWidget {
  const _PhotoCropUploadDialog({
    required this.originalBytes,
    required this.onUpload,
  });

  final Uint8List originalBytes;
  final Future<void> Function(Uint8List croppedBytes) onUpload;

  @override
  State<_PhotoCropUploadDialog> createState() => _PhotoCropUploadDialogState();
}

class _PhotoCropUploadDialogState extends State<_PhotoCropUploadDialog> {
  final _cropController = CropController();
  bool _editorReady = false;
  bool _cropping = false;
  bool _uploading = false;
  Uint8List? _croppedBytes;
  String? _error;

  void _triggerCrop() {
    if (!_editorReady || _cropping || _uploading) return;
    setState(() {
      _cropping = true;
      _error = null;
    });
    _cropController.cropCircle();
  }

  Future<void> _submitUpload() async {
    final bytes = _croppedBytes;
    if (bytes == null || _uploading) return;
    setState(() {
      _uploading = true;
      _error = null;
    });
    try {
      await widget.onUpload(bytes);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _uploading = false;
        _error = e.toString().replaceAll('Exception: ', '');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final showingPreview = _croppedBytes != null;
    return PopScope(
      canPop: !_cropping && !_uploading,
      child: Dialog.fullscreen(
        child: Scaffold(
          backgroundColor: portalNavy,
          appBar: AppBar(
            backgroundColor: portalNavy,
            foregroundColor: Colors.white,
            leading: IconButton(
              icon: const Icon(Icons.close_rounded),
              onPressed: (_cropping || _uploading)
                  ? null
                  : () => Navigator.of(context).pop(false),
            ),
            title: Text(
              showingPreview ? 'Preview & Upload Photo' : 'Crop Profile Photo',
              style: portalType(
                17,
                color: Colors.white,
                weight: FontWeight.w700,
              ),
            ),
          ),
          body: SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: showingPreview
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(4),
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: portalTeal,
                                          width: 3,
                                        ),
                                      ),
                                      child: CircleAvatar(
                                        radius: 110,
                                        backgroundColor: const Color(
                                          0xffd6ebff,
                                        ),
                                        backgroundImage: MemoryImage(
                                          _croppedBytes!,
                                        ),
                                      ),
                                    ),
                                    if (_uploading)
                                      Container(
                                        width: 228,
                                        height: 228,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.black.withValues(
                                            alpha: 0.55,
                                          ),
                                        ),
                                        child: const Center(
                                          child: SizedBox(
                                            width: 48,
                                            height: 48,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 3.5,
                                              color: Colors.white,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Text(
                                  _uploading
                                      ? 'Uploading photo, please wait...'
                                      : 'Ready to upload this photo to your profile.',
                                  style: portalType(
                                    13.5,
                                    color: _uploading
                                        ? Colors.white
                                        : Colors.white70,
                                    weight: _uploading
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          )
                        : Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(16),
                              child: Crop(
                                controller: _cropController,
                                image: widget.originalBytes,
                                withCircleUi: true,
                                aspectRatio: 1,
                                baseColor: const Color(0xff0b192c),
                                maskColor: Colors.black.withValues(alpha: 0.65),
                                onStatusChanged: (status) {
                                  if (status == CropStatus.ready &&
                                      !_editorReady &&
                                      mounted) {
                                    setState(() => _editorReady = true);
                                  }
                                },
                                onCropped: (result) {
                                  if (!mounted) return;
                                  switch (result) {
                                    case CropSuccess(:final croppedImage):
                                      setState(() {
                                        _croppedBytes = croppedImage;
                                        _cropping = false;
                                        _error = null;
                                      });
                                    case CropFailure(:final cause):
                                      setState(() {
                                        _cropping = false;
                                        _error = 'Crop failed: $cause';
                                      });
                                  }
                                },
                              ),
                            ),
                            if (!_editorReady || _cropping)
                              const Center(
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                ),
                              ),
                          ],
                        ),
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: portalType(
                      12.5,
                      color: const Color(0xffffb4ab),
                      weight: FontWeight.w600,
                    ),
                  ),
                ),
              Container(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.25),
                ),
                child: Row(
                  children: [
                    if (showingPreview)
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white38),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _uploading
                              ? null
                              : () => setState(() {
                                  _croppedBytes = null;
                                  _error = null;
                                }),
                          icon: const Icon(Icons.crop_rounded),
                          label: const Text('Re-crop'),
                        ),
                      )
                    else
                      Expanded(
                        child: OutlinedButton(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Colors.white38),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _cropping
                              ? null
                              : () => Navigator.of(context).pop(false),
                          child: const Text('Cancel'),
                        ),
                      ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: portalTeal,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        onPressed: showingPreview
                            ? (_uploading ? null : _submitUpload)
                            : ((!_editorReady || _cropping)
                                  ? null
                                  : _triggerCrop),
                        icon: (_cropping || _uploading)
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : Icon(
                                showingPreview
                                    ? Icons.cloud_upload_outlined
                                    : Icons.crop_rounded,
                              ),
                        label: Text(
                          showingPreview
                              ? (_uploading ? 'Uploading...' : 'Upload Photo')
                              : (_cropping ? 'Cropping...' : 'Crop & Preview'),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}
