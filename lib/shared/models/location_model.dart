import 'user_model.dart';

class LocationModel {
  const LocationModel({
    required this.userId,
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.updatedAt,
  });

  final String userId;
  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime updatedAt;

  factory LocationModel.fromJson(Map<String, dynamic> json) => LocationModel(
        userId: (json['userId'] ?? '').toString(),
        latitude: (json['latitude'] as num?)?.toDouble() ?? 0.0,
        longitude: (json['longitude'] as num?)?.toDouble() ?? 0.0,
        accuracy: (json['accuracy'] as num?)?.toDouble() ?? 0.0,
        updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'userId': userId,
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': accuracy,
        'updatedAt': updatedAt.toIso8601String(),
      };
}

class NearbyMemberLocation {
  const NearbyMemberLocation({
    required this.member,
    required this.location,
    required this.isPresentToday,
    this.distanceMeters,
  });

  final UserModel member;
  final LocationModel location;
  final bool isPresentToday;
  final double? distanceMeters;

  bool isFresh(int maxAgeSeconds) =>
      DateTime.now().difference(location.updatedAt).inSeconds <= maxAgeSeconds;
}
