import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app/constants/app_config.dart';
import '../../../core/location/distance_calculator.dart';
import '../../../core/location/location_provider.dart';
import '../../../core/providers/app_providers.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/models/location_model.dart';
import '../../authentication/providers/auth_provider.dart';

class AdminMapState {
  const AdminMapState({
    this.isLoading = false,
    this.adminLocation,
    this.nearbyMembers = const [],
    this.radiusMeters = AppConfig.defaultAttendanceRadiusMeters,
    this.minimumAccuracyMeters = AppConfig.defaultMinimumAccuracyMeters,
    this.locationFreshnessSeconds = AppConfig.defaultLocationFreshnessSeconds,
    this.permissionStatus = LocationPermissionStatus.granted,
    this.lastDetectionMessage,
    this.errorMessage,
  });

  final bool isLoading;
  final LocationModel? adminLocation;
  final List<NearbyMemberLocation> nearbyMembers;
  final double radiusMeters;
  final double minimumAccuracyMeters;
  final int locationFreshnessSeconds;
  final LocationPermissionStatus permissionStatus;
  final String? lastDetectionMessage;
  final String? errorMessage;

  bool get isGpsAccuracySufficient =>
      adminLocation != null && adminLocation!.accuracy <= minimumAccuracyMeters;

  AdminMapState copyWith({
    bool? isLoading,
    LocationModel? adminLocation,
    List<NearbyMemberLocation>? nearbyMembers,
    double? radiusMeters,
    double? minimumAccuracyMeters,
    int? locationFreshnessSeconds,
    LocationPermissionStatus? permissionStatus,
    String? lastDetectionMessage,
    bool clearDetectionMessage = false,
    String? errorMessage,
    bool clearError = false,
  }) {
    return AdminMapState(
      isLoading: isLoading ?? this.isLoading,
      adminLocation: adminLocation ?? this.adminLocation,
      nearbyMembers: nearbyMembers ?? this.nearbyMembers,
      radiusMeters: radiusMeters ?? this.radiusMeters,
      minimumAccuracyMeters:
          minimumAccuracyMeters ?? this.minimumAccuracyMeters,
      locationFreshnessSeconds:
          locationFreshnessSeconds ?? this.locationFreshnessSeconds,
      permissionStatus: permissionStatus ?? this.permissionStatus,
      lastDetectionMessage: clearDetectionMessage
          ? null
          : (lastDetectionMessage ?? this.lastDetectionMessage),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class AdminMapNotifier extends Notifier<AdminMapState> {
  StreamSubscription<LocationReading>? _locationSub;
  Timer? _nearbyRefreshTimer;
  final Map<String, DateTime> _cooldowns = {};
  final Set<String> _markedDailyKeys = {};

  @override
  AdminMapState build() {
    ref.onDispose(() {
      _locationSub?.cancel();
      _nearbyRefreshTimer?.cancel();
    });
    Future.microtask(initialize);
    return const AdminMapState(isLoading: true);
  }

  Future<void> initialize() async {
    final user = ref.read(authProvider).user;
    final busId = user?.busId ?? 'BUS-101';
    try {
      final perm = await ref
          .read(locationProviderService)
          .checkAndRequestPermission();
      LocationModel? adminLoc;

      // 1. First get the admin's current GPS location.
      if (perm == LocationPermissionStatus.granted ||
          perm == LocationPermissionStatus.grantedWhenInUse) {
        try {
          final reading = await ref
              .read(locationProviderService)
              .getCurrentLocation();
          adminLoc = LocationModel(
            userId: user?.id ?? 'ADM-001',
            latitude: reading.latitude,
            longitude: reading.longitude,
            accuracy: reading.accuracyMeters,
            updatedAt: reading.timestamp,
          );
          // 2. Share with backend API (non-blocking if offline/404).
          try {
            await ref
                .read(locationRepositoryProvider)
                .updateAdminLocation(adminLoc);
          } catch (_) {}
        } catch (_) {}
      }

      // 3. Fallback to last saved backend location if GPS failed.
      if (adminLoc == null) {
        try {
          adminLoc = await ref
              .read(locationRepositoryProvider)
              .getAdminLocation(busId: busId);
        } catch (_) {}
      }

      state = state.copyWith(
        permissionStatus: perm,
        adminLocation: adminLoc,
        isLoading: false,
      );
      await refreshNearbyMembers();
      _startLocationTracking();
      _nearbyRefreshTimer?.cancel();
      _nearbyRefreshTimer = Timer.periodic(
        const Duration(seconds: 8),
        (_) => refreshNearbyMembers(),
      );
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: 'Failed to initialize map: $e',
      );
    }
  }

  void _startLocationTracking() {
    _locationSub?.cancel();
    _locationSub = ref
        .read(locationProviderService)
        .watchLocation(distanceFilterMeters: 2)
        .listen((reading) async {
          final user = ref.read(authProvider).user;
          final loc = LocationModel(
            userId: user?.id ?? 'ADM-001',
            latitude: reading.latitude,
            longitude: reading.longitude,
            accuracy: reading.accuracyMeters,
            updatedAt: reading.timestamp,
          );
          state = state.copyWith(adminLocation: loc);
          await ref.read(locationRepositoryProvider).updateAdminLocation(loc);
          await refreshNearbyMembers();
        });
  }

  Future<void> refreshNearbyMembers() async {
    final adminLoc = state.adminLocation;
    if (adminLoc == null) return;
    final user = ref.read(authProvider).user;
    final busId = user?.busId ?? 'BUS-101';

    final allMembers = await ref
        .read(locationRepositoryProvider)
        .getNearbyMembers(
          busId: busId,
          latitude: adminLoc.latitude,
          longitude: adminLoc.longitude,
          radiusMeters: AppConfig.adminMapVisibilityRadiusMeters,
        );

    // Only show members within 1 km (1000 m) of the admin's current location.
    final visibleMembers = allMembers.where((item) {
      final distance =
          item.distanceMeters ??
          DistanceCalculator.haversineMeters(
            lat1: adminLoc.latitude,
            lon1: adminLoc.longitude,
            lat2: item.location.latitude,
            lon2: item.location.longitude,
          );
      return distance <= AppConfig.adminMapVisibilityRadiusMeters;
    }).toList();

    state = state.copyWith(nearbyMembers: visibleMembers);

    await _runAutomaticAttendance(adminLoc, visibleMembers, busId);
  }

  Future<void> _runAutomaticAttendance(
    LocationModel adminLoc,
    List<NearbyMemberLocation> members,
    String busId,
  ) async {
    if (!state.isGpsAccuracySufficient) return;
    final todayKey = AppDateUtils.toApiDate(AppDateUtils.todayLocal());

    for (final item in members) {
      if (item.isPresentToday) continue;
      if (!item.isFresh(state.locationFreshnessSeconds)) continue;
      if (item.location.accuracy > state.minimumAccuracyMeters) continue;

      final distance = DistanceCalculator.haversineMeters(
        lat1: adminLoc.latitude,
        lon1: adminLoc.longitude,
        lat2: item.location.latitude,
        lon2: item.location.longitude,
      );

      if (distance <= state.radiusMeters) {
        final dailyKey = '$todayKey-$busId-${item.member.id}';
        if (_markedDailyKeys.contains(dailyKey)) continue;

        final lastAttempt = _cooldowns[item.member.id];
        if (lastAttempt != null &&
            DateTime.now().difference(lastAttempt).inSeconds <
                AppConfig.attendanceDetectionCooldownSeconds) {
          continue;
        }

        _cooldowns[item.member.id] = DateTime.now();
        try {
          await ref
              .read(attendanceRepositoryProvider)
              .markPresent(
                memberId: item.member.id,
                busId: busId,
                date: todayKey,
                markedBy: 'AUTO_PROXIMITY',
              );
          _markedDailyKeys.add(dailyKey);
          state = state.copyWith(
            lastDetectionMessage:
                '${item.member.name} detected within ${distance.toStringAsFixed(1)}m — marked PRESENT',
          );
        } catch (_) {}
      }
    }

    // Refresh list to reflect newly marked members
    final updated = await ref
        .read(locationRepositoryProvider)
        .getNearbyMembers(
          busId: busId,
          latitude: adminLoc.latitude,
          longitude: adminLoc.longitude,
          radiusMeters: state.radiusMeters,
        );
    state = state.copyWith(nearbyMembers: updated);
  }

  Future<void> manualMarkPresent(String memberId) async {
    final user = ref.read(authProvider).user;
    final busId = user?.busId ?? 'BUS-101';
    final todayKey = AppDateUtils.toApiDate(AppDateUtils.todayLocal());
    await ref
        .read(attendanceRepositoryProvider)
        .markPresent(
          memberId: memberId,
          busId: busId,
          date: todayKey,
          markedBy: user?.id ?? 'ADM-001',
        );
    await refreshNearbyMembers();
  }

  void updateRadius(double radiusMeters) {
    state = state.copyWith(radiusMeters: radiusMeters);
  }

  void clearDetectionMessage() {
    state = state.copyWith(clearDetectionMessage: true);
  }
}

final adminMapProvider = NotifierProvider<AdminMapNotifier, AdminMapState>(
  AdminMapNotifier.new,
);
