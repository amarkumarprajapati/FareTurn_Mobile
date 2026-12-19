import '../../shared/models/location_model.dart';

abstract class LocationRepository {
  Future<void> updateAdminLocation(LocationModel location);
  Future<void> updateMemberLocation(LocationModel location);
  Future<List<NearbyMemberLocation>> getNearbyMembers({
    required String busId,
    required double latitude,
    required double longitude,
    required double radiusMeters,
  });
  Future<LocationModel?> getAdminLocation({required String busId});
}
