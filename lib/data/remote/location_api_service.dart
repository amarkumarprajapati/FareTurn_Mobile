import 'package:flutter/foundation.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../shared/models/location_model.dart';
import '../../shared/models/user_model.dart';
import '../repositories/location_repository.dart';

class LocationApiService implements LocationRepository {
  LocationApiService({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  @override
  Future<void> updateAdminLocation(LocationModel location) async {
    debugPrint(
      '[LOCATION] Sending admin location: ${location.latitude}, ${location.longitude}',
    );
    await _apiClient.post(
      ApiEndpoints.adminLocationUpdate,
      data: {'latitude': location.latitude, 'longitude': location.longitude},
    );
    debugPrint('[LOCATION] Admin location sent successfully');
  }

  @override
  Future<void> updateMemberLocation(LocationModel location) async {
    debugPrint(
      '[LOCATION] Sending member location: ${location.latitude}, ${location.longitude}',
    );
    await _apiClient.post(
      ApiEndpoints.memberLocationUpdate,
      data: {'latitude': location.latitude, 'longitude': location.longitude},
    );
    debugPrint('[LOCATION] Member location sent successfully');
  }

  @override
  Future<List<NearbyMemberLocation>> getNearbyMembers({
    required String busId,
    required double latitude,
    required double longitude,
    required double radiusMeters,
  }) async {
    final res = await _apiClient.get(
      ApiEndpoints.nearbyMembers,
      queryParameters: {
        'busId': busId,
        'latitude': latitude,
        'longitude': longitude,
        'radius': radiusMeters,
      },
    );
    final payload = res.data as Map<String, dynamic>;
    final list =
        (payload['members'] as List<dynamic>?) ??
        (payload['data'] as List<dynamic>?) ??
        [];
    return list.map((raw) {
      final map = raw as Map<String, dynamic>;
      return NearbyMemberLocation(
        member: UserModel.fromJson(map['member'] as Map<String, dynamic>),
        location: LocationModel.fromJson(
          map['location'] as Map<String, dynamic>,
        ),
        isPresentToday: map['isPresentToday'] as bool? ?? false,
        distanceMeters: (map['distanceMeters'] as num?)?.toDouble(),
      );
    }).toList();
  }

  @override
  Future<LocationModel?> getAdminLocation({required String busId}) async {
    final res = await _apiClient.get(
      ApiEndpoints.locationAdmin,
      queryParameters: {'busId': busId},
    );
    final payload = res.data as Map<String, dynamic>;
    final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
    return LocationModel.fromJson(data);
  }
}
