class BusModel {
  const BusModel({
    required this.id,
    required this.name,
    required this.adminId,
    this.routeNumber,
  });

  final String id;
  final String name;
  final String adminId;
  final String? routeNumber;

  factory BusModel.fromJson(Map<String, dynamic> json) => BusModel(
        id: json['id'] as String? ?? '',
        name: json['name'] as String? ?? '',
        adminId: json['adminId'] as String? ?? '',
        routeNumber: json['routeNumber'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'adminId': adminId,
        'routeNumber': routeNumber,
      };
}
