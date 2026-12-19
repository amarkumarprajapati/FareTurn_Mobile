import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart' hide DistanceCalculator;

import '../../../app/constants/app_config.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/location/distance_calculator.dart';
import '../../../core/utils/date_utils.dart';
import '../../../shared/models/location_model.dart';
import 'admin_map_provider.dart';

class AdminMapScreen extends ConsumerStatefulWidget {
  const AdminMapScreen({super.key});

  @override
  ConsumerState<AdminMapScreen> createState() => _AdminMapScreenState();
}

class _AdminMapScreenState extends ConsumerState<AdminMapScreen> {
  final MapController _mapController = MapController();

  @override
  Widget build(BuildContext context) {
    final mapState = ref.watch(adminMapProvider);
    final adminLoc = mapState.adminLocation;
    final center = adminLoc != null
        ? LatLng(adminLoc.latitude, adminLoc.longitude)
        : const LatLng(19.2183, 72.9781);

    ref.listen<AdminMapState>(adminMapProvider, (prev, next) {
      if (next.adminLocation != null &&
          prev?.adminLocation == null) {
        _mapController.move(
          LatLng(next.adminLocation!.latitude, next.adminLocation!.longitude),
          18.0,
        );
      }
      if (next.lastDetectionMessage != null &&
          next.lastDetectionMessage != prev?.lastDetectionMessage) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.lastDetectionMessage!),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
        ref.read(adminMapProvider.notifier).clearDetectionMessage();
      }
    });

    return Column(
      children: [
        Container(
          color: AppColors.surface,
          child: SafeArea(
            bottom: false,
            child: SizedBox(
              height: kToolbarHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Live Bus Map',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Refresh Nearby Members',
                      icon: const Icon(
                        Icons.refresh_rounded,
                        color: AppColors.textPrimary,
                      ),
                      onPressed: () => ref
                          .read(adminMapProvider.notifier)
                          .refreshNearbyMembers(),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: Stack(
            children: [
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: center,
                  initialZoom: 18.0,
                  maxZoom: 19.0,
                  minZoom: 4.0,
                ),
                children: [
                  TileLayer(
                    urlTemplate: AppConfig.osmTileUrlTemplate,
                    userAgentPackageName: AppConfig.osmUserAgentPackageName,
                  ),
                  if (adminLoc != null)
                    CircleLayer(
                      circles: [
                        CircleMarker(
                          point: center,
                          radius: mapState.radiusMeters,
                          useRadiusInMeter: true,
                          color: AppColors.secondary.withValues(alpha: 0.14),
                          borderColor: AppColors.secondary,
                          borderStrokeWidth: 2,
                        ),
                      ],
                    ),
                  MarkerLayer(
                    markers: [
                      if (adminLoc != null)
                        Marker(
                          point: center,
                          width: 84,
                          height: 64,
                          child: const _MapPin(
                            label: 'ADMIN',
                            color: Color(0xFF14B8A6),
                            icon: Icons.directions_bus_rounded,
                          ),
                        ),
                      ...mapState.nearbyMembers.map((item) {
                        final color = item.isPresentToday
                            ? AppColors.success
                            : AppColors.warning;
                        final label = item.member.name.isNotEmpty
                            ? item.member.name
                            : (item.isPresentToday ? 'PRESENT' : 'MEMBER');
                        return Marker(
                          point: LatLng(
                            item.location.latitude,
                            item.location.longitude,
                          ),
                          width: 90,
                          height: 64,
                          child: GestureDetector(
                            onTap: () =>
                                _showMemberSheet(context, item, mapState),
                            child: _MapPin(
                              label: label,
                              color: color,
                              icon: Icons.person_pin_circle_rounded,
                            ),
                          ),
                        );
                      }),
                    ],
                  ),
                  const RichAttributionWidget(
                    attributions: [
                      TextSourceAttribution('OpenStreetMap contributors'),
                    ],
                  ),
                ],
              ),
              // Top status card
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: const BoxDecoration(
                                shape: BoxShape.circle,
                                color: AppColors.success,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Auto-attendance active (${mapState.radiusMeters.toInt()}m)',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Icon(
                              Icons.gps_fixed_rounded,
                              size: 14,
                              color: mapState.isGpsAccuracySufficient
                                  ? AppColors.success
                                  : AppColors.warning,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              adminLoc != null
                                  ? 'GPS Accuracy: ±${adminLoc.accuracy.toStringAsFixed(1)}m '
                                        '(${mapState.isGpsAccuracySufficient ? "Good" : "Low - use manual fallback"})'
                                  : 'Acquiring GPS...',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // Get Current Location floating button
              Positioned(
                bottom: 84,
                right: 16,
                child: FloatingActionButton.small(
                  heroTag: 'admin_my_location',
                  tooltip: 'Get Current Location',
                  backgroundColor: AppColors.surface,
                  foregroundColor: AppColors.secondary,
                  elevation: 3,
                  shape: const CircleBorder(),
                  onPressed: () async {
                    final current = ref.read(adminMapProvider).adminLocation;
                    if (current != null) {
                      _mapController.move(
                        LatLng(current.latitude, current.longitude),
                        18.0,
                      );
                    }
                    await ref.read(adminMapProvider.notifier).initialize();
                    final updated = ref.read(adminMapProvider).adminLocation;
                    if (updated != null) {
                      _mapController.move(
                        LatLng(updated.latitude, updated.longitude),
                        18.0,
                      );
                    }
                  },
                  child: const Icon(Icons.my_location_rounded),
                ),
              ),
              // Bottom legend
              const Positioned(
                bottom: 16,
                left: 12,
                right: 12,
                child: Card(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _LegendItem(color: AppColors.secondary, label: 'ADMIN'),
                        _LegendItem(color: AppColors.success, label: 'PRESENT'),
                        _LegendItem(color: AppColors.warning, label: 'NEARBY'),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  void _showMemberSheet(
    BuildContext context,
    NearbyMemberLocation item,
    AdminMapState mapState,
  ) {
    final distanceText = item.distanceMeters != null
        ? DistanceCalculator.formatDistance(item.distanceMeters!)
        : 'Unknown';
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: AppColors.primary,
                    child: Text(
                      item.member.initials,
                      style: const TextStyle(color: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.member.name,
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          '${item.member.id} • ${item.member.mobile}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Chip(
                    label: Text(
                      item.isPresentToday ? 'PRESENT' : 'NOT MARKED',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    backgroundColor: item.isPresentToday
                        ? AppColors.success
                        : AppColors.warning,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SheetRow(label: 'Distance from Admin', value: distanceText),
              _SheetRow(
                label: 'Last Location Update',
                value: AppDateUtils.formatAge(item.location.updatedAt),
              ),
              _SheetRow(
                label: 'GPS Accuracy',
                value: '±${item.location.accuracy.toStringAsFixed(1)} m',
              ),
              const SizedBox(height: 16),
              if (!item.isPresentToday)
                ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                  ),
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await ref
                        .read(adminMapProvider.notifier)
                        .manualMarkPresent(item.member.id);
                  },
                  icon: const Icon(Icons.check_circle_outline),
                  label: const Text('MARK PRESENT MANUALLY'),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _MapPin extends StatelessWidget {
  const _MapPin({required this.label, required this.color, required this.icon});

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Icon(icon, color: color, size: 30),
      ],
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

class _SheetRow extends StatelessWidget {
  const _SheetRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
