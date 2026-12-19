import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/utils/app_toast.dart';
import '../../authentication/providers/auth_provider.dart';
import '../map/admin_map_provider.dart';

class AdminProfileScreen extends ConsumerStatefulWidget {
  const AdminProfileScreen({super.key});

  @override
  ConsumerState<AdminProfileScreen> createState() => _AdminProfileScreenState();
}

class _AdminProfileScreenState extends ConsumerState<AdminProfileScreen> {
  bool _notificationsEnabled = true;

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    final mapState = ref.watch(adminMapProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Admin Profile & Settings')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      user?.initials ?? 'AD',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Admin',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'ID: ${user?.id ?? '-'} • ${user?.mobile ?? '-'}',
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user?.busName ?? user?.busId ?? 'BUS-101',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.radar_rounded),
                  title: const Text('Attendance Proximity Radius'),
                  subtitle: Text(
                    'Current: ${mapState.radiusMeters.toInt()} metres (GPS estimate)',
                  ),
                ),
                Slider(
                  min: 5,
                  max: 50,
                  divisions: 9,
                  value: mapState.radiusMeters.clamp(5, 50),
                  label: '${mapState.radiusMeters.toInt()} m',
                  onChanged: (v) =>
                      ref.read(adminMapProvider.notifier).updateRadius(v),
                ),
                const SizedBox(height: 4),
                ListTile(
                  leading: const Icon(Icons.location_on_outlined),
                  title: const Text('Location Permission Status'),
                  subtitle: Text(mapState.permissionStatus.name),
                ),
                const SizedBox(height: 4),
                SwitchListTile(
                  secondary: const Icon(Icons.notifications_outlined),
                  title: const Text('Detection Notifications'),
                  value: _notificationsEnabled,
                  onChanged: (v) => setState(() => _notificationsEnabled = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
              if (context.mounted) {
                AppToast.showInfo(context, 'Logged out successfully');
                context.go('/');
              }
            },
            icon: const Icon(Icons.logout_rounded),
            label: const Text('LOGOUT'),
          ),
        ],
      ),
    );
  }
}
