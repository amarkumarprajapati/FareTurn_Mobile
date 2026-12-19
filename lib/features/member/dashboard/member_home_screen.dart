import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/location/location_provider.dart';
import '../../../core/notifications/local_notification_service.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/app_toast.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/models/attendance_model.dart';
import '../../../shared/models/location_model.dart';
import '../../../shared/models/payment_model.dart';
import '../../authentication/providers/auth_provider.dart';

class MemberHomeScreen extends ConsumerStatefulWidget {
  const MemberHomeScreen({super.key});

  @override
  ConsumerState<MemberHomeScreen> createState() => _MemberHomeScreenState();
}

class _MemberHomeScreenState extends ConsumerState<MemberHomeScreen> {
  bool _loading = true;
  AttendanceModel? _todayAttendance;
  PaymentModel? _todayPayment;
  LocationModel? _memberLocation;
  Timer? _locationPeriodicTimer;
  Timer? _locationStopTimer;

  @override
  void initState() {
    super.initState();
    _loadStatus();
    _startFiveMinuteLocationWindow();
  }

  @override
  void dispose() {
    _locationPeriodicTimer?.cancel();
    _locationStopTimer?.cancel();
    super.dispose();
  }

  void _startFiveMinuteLocationWindow() {
    _locationPeriodicTimer?.cancel();
    _locationStopTimer?.cancel();

    // Send location every 1 minute for up to 5 minutes.
    _locationPeriodicTimer = Timer.periodic(
      const Duration(minutes: 1),
      (_) => _sendMemberLocation(),
    );

    // Stop sending location automatically after 5 minutes.
    _locationStopTimer = Timer(const Duration(minutes: 5), () {
      _locationPeriodicTimer?.cancel();
      _locationPeriodicTimer = null;
    });
  }

  Future<void> _sendMemberLocation() async {
    final user = ref.read(authProvider).user;
    if (user == null) return;
    try {
      final reading =
          await ref.read(locationProviderService).getCurrentLocation();
      final loc = LocationModel(
        userId: user.id,
        latitude: reading.latitude,
        longitude: reading.longitude,
        accuracy: reading.accuracyMeters,
        updatedAt: reading.timestamp,
      );
      await ref.read(locationRepositoryProvider).updateMemberLocation(loc);
      if (mounted) {
        setState(() => _memberLocation = loc);
        AppToast.showSuccess(context, 'Location sent successfully!');
      }
    } catch (_) {}
  }

  Future<void> _loadStatus() async {
    setState(() => _loading = true);
    try {
      final perm = await ref
          .read(locationProviderService)
          .checkAndRequestPermission();
      final user = ref.read(authProvider).user;
      if (user == null) {
        setState(() => _loading = false);
        return;
      }

      LocationModel? loc;
      if (perm == LocationPermissionStatus.granted ||
          perm == LocationPermissionStatus.grantedWhenInUse) {
        try {
          final reading =
              await ref.read(locationProviderService).getCurrentLocation();
          loc = LocationModel(
            userId: user.id,
            latitude: reading.latitude,
            longitude: reading.longitude,
            accuracy: reading.accuracyMeters,
            updatedAt: reading.timestamp,
          );
          await ref.read(locationRepositoryProvider).updateMemberLocation(loc);
          if (mounted) {
            AppToast.showSuccess(context, 'Location sent successfully!');
          }
        } catch (_) {}
      }
      final todayKey = AppDateUtils.toApiDate(AppDateUtils.todayLocal());

      final attList = await ref
          .read(memberRepositoryProvider)
          .getMemberAttendance(user.id);
      final payList = await ref
          .read(memberRepositoryProvider)
          .getMemberPayments(user.id);

      if (!mounted) return;
      final todayPay = payList.where((p) => p.dateKey == todayKey).firstOrNull;
      if (todayPay?.isPaid ?? false) {
        await LocalNotificationService.instance.cancelPaymentReminder();
      } else {
        await LocalNotificationService.instance.schedulePaymentReminder();
      }

      final todayAtt = attList.where((a) => a.date == todayKey).firstOrNull;
      if (todayAtt?.isPresent ?? false) {
        await LocalNotificationService.instance
            .showAttendanceMarkedNotification();
        if (mounted) {
          AppToast.showSuccess(context, 'You are marked as PRESENT!');
        }
      }

      setState(() {
        _todayAttendance = todayAtt;
        _todayPayment = todayPay;
        _memberLocation = loc;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      AppToast.showError(context, 'Failed to load status. Pull to refresh.');
    }
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) {
      AppToast.showInfo(context, 'Logged out successfully');
      context.go('/');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final today = AppDateUtils.todayLocal();

    final String attendanceLabel;
    final Color attendanceColor;
    final IconData attendanceIcon;
    if (_todayAttendance == null) {
      attendanceLabel = 'NOT MARKED';
      attendanceColor = AppColors.warning;
      attendanceIcon = Icons.schedule_rounded;
    } else if (_todayAttendance!.isPresent) {
      attendanceLabel = 'PRESENT';
      attendanceColor = AppColors.success;
      attendanceIcon = Icons.check_circle_rounded;
    } else {
      attendanceLabel = 'ABSENT';
      attendanceColor = AppColors.danger;
      attendanceIcon = Icons.cancel_rounded;
    }

    final isPaid = _todayPayment?.isPaid ?? false;
    final paymentLabel = isPaid ? 'PAID' : 'PENDING';
    final paymentColor = isPaid ? AppColors.success : AppColors.warning;

    return Scaffold(
      appBar: AppBar(
        title: const Text('FareTurn'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadStatus,
          ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout_rounded),
            onPressed: _logout,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadStatus,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Profile Hero Card
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [AppColors.primary, AppColors.secondary],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primary.withValues(alpha: 0.2),
                          blurRadius: 14,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: Colors.white.withValues(alpha: 0.2),
                          child: Text(
                            user?.initials ?? 'M',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'PASSENGER PASS',
                                style: TextStyle(
                                  color: AppColors.gold,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                user?.name ?? 'Passenger',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'ID: ${user?.id ?? '-'} • ${user?.mobile ?? '-'}',
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.gold.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  user?.busName ?? user?.busId ?? 'BUS-101',
                                  style: const TextStyle(
                                    color: AppColors.gold,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  // Date Banner
                  Card(
                    child: ListTile(
                      leading: const Icon(
                        Icons.calendar_today_rounded,
                        color: AppColors.secondary,
                      ),
                      title: const Text(
                        'Today',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      trailing: Text(
                        AppDateUtils.toDisplayDate(today),
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'TODAY\'S OVERVIEW',
                      style: TextStyle(
                        color: AppColors.gold,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ),
                  // 2-Column Status Grid
                  Row(
                    children: [
                      Expanded(
                        child: _StatusCard(
                          title: 'Attendance',
                          status: attendanceLabel,
                          color: attendanceColor,
                          icon: attendanceIcon,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _StatusCard(
                          title: 'Daily Fee (₹20)',
                          status: paymentLabel,
                          color: paymentColor,
                          icon: Icons.currency_rupee_rounded,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  // Current Location Card
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: AppColors.secondary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.my_location_rounded,
                              color: AppColors.secondary,
                              size: 22,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Current Location',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _memberLocation != null
                                      ? '${_memberLocation!.latitude.toStringAsFixed(5)}, ${_memberLocation!.longitude.toStringAsFixed(5)} (±${_memberLocation!.accuracy.toStringAsFixed(0)}m)'
                                      : 'Location not available',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _loadStatus,
                            icon: const Icon(Icons.refresh_rounded, size: 18),
                            label: const Text('Update'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

class _StatusCard extends StatelessWidget {
  const _StatusCard({
    required this.title,
    required this.status,
    required this.color,
    required this.icon,
  });

  final String title;
  final String status;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              status,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
