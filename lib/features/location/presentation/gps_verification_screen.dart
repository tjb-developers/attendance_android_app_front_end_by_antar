import '../../home/presentation/duty_header.dart';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../shared/widgets/app_button.dart';
import '../../../shared/widgets/app_card.dart';
import '../../../shared/widgets/app_footer.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/location_provider.dart';

class GpsVerificationScreen extends ConsumerWidget {
  const GpsVerificationScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final locationState = ref.watch(locationProvider);
    final office = authState.employee?.assignedOffice;

    final officeLat = office?.latitude ?? AppConstants.fallbackOfficeLat;
    final officeLng = office?.longitude ?? AppConstants.fallbackOfficeLng;
    final radius = office?.radiusMeters ?? 100.0;
    final officeName = office?.officeName ?? 'Headquarters Office';

    final isInside = locationState.isInsideOffice;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: const PortalPageBar('GPS Location Verification'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Header Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: isInside ? AppColors.greenLight : AppColors.redLight,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: isInside
                      ? AppColors.greenWorking
                      : AppColors.redAbsent,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: isInside
                          ? AppColors.greenWorking
                          : AppColors.redAbsent,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      isInside
                          ? Icons.check_circle_rounded
                          : Icons.location_off_rounded,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          isInside
                              ? 'Within Attendance Radius'
                              : 'Outside Attendance Radius',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: isInside
                                ? AppColors.greenWorking
                                : AppColors.redAbsent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          isInside
                              ? 'You are eligible to check in and complete attendance actions.'
                              : 'You must be within 100 meters of your assigned office.',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textDark.withOpacity(0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Office Information Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(
                        Icons.business_rounded,
                        color: AppColors.royalBlue,
                        size: 20,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Assigned Office Details',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _buildDetailRow('Office Name', officeName),
                  _buildDetailRow(
                    'Address',
                    office?.address ?? 'Main Campus, Sector 5',
                  ),
                  _buildDetailRow('Allowed Radius', '${radius.round()} meters'),
                  _buildDetailRow('Target Accuracy', '< 30 meters'),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Current Device Location Card
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.my_location_rounded,
                            color: AppColors.royalBlue,
                            size: 20,
                          ),
                          SizedBox(width: 8),
                          Text(
                            'Live GPS Coordinates',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textDark,
                            ),
                          ),
                        ],
                      ),
                      if (locationState.isMocking)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.amberPendingLight,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: AppColors.amberPending),
                          ),
                          child: const Text(
                            'SIMULATED',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: AppColors.amberPending,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  _buildDetailRow(
                    'Latitude',
                    locationState.latitude.toStringAsFixed(6),
                  ),
                  _buildDetailRow(
                    'Longitude',
                    locationState.longitude.toStringAsFixed(6),
                  ),
                  _buildDetailRow(
                    'Distance from Office',
                    '${locationState.distanceMeters.round()} meters',
                  ),
                  _buildDetailRow(
                    'GPS Accuracy',
                    '±${locationState.accuracy.toStringAsFixed(1)} m',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Refresh Location Button
            AppButton(
              label: 'Refresh GPS Position',
              icon: Icons.refresh_rounded,
              variant: AppButtonVariant.outlined,
              isLoading: locationState.isLoading,
              onPressed: () {
                ref
                    .read(locationProvider.notifier)
                    .updateCurrentLocation(
                      officeLat: officeLat,
                      officeLng: officeLng,
                      radiusMeters: radius,
                    );
              },
            ),
            const SizedBox(height: 16),
            const AppFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          Flexible(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }
}
