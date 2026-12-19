enum AttendanceMethod { automatic, manual }

class AttendanceModel {
  const AttendanceModel({
    required this.id,
    required this.memberId,
    required this.busId,
    required this.date,
    required this.isPresent,
    required this.attendanceMethod,
    this.markedAt,
    this.markedBy,
    this.latitude,
    this.longitude,
  });

  final String id;
  final String memberId;
  final String busId;
  final String date; // YYYY-MM-DD local calendar date
  final bool isPresent;
  final AttendanceMethod attendanceMethod;
  final DateTime? markedAt;
  final String? markedBy;
  final double? latitude;
  final double? longitude;

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    final methodStr =
        (json['attendanceMethod'] as String? ?? 'manual').toLowerCase();
    final markedRaw = json['presentAt'] ?? json['markedAt'];
    return AttendanceModel(
      id: (json['attendanceId'] ?? json['id'] ?? '').toString(),
      memberId: (json['memberId'] ?? '').toString(),
      busId: (json['busId'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      isPresent: (json['present'] ?? json['isPresent']) as bool? ?? false,
      attendanceMethod: methodStr == 'automatic'
          ? AttendanceMethod.automatic
          : AttendanceMethod.manual,
      markedAt: markedRaw != null
          ? DateTime.tryParse(markedRaw.toString())
          : null,
      markedBy: json['markedBy']?.toString(),
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'memberId': memberId,
        'busId': busId,
        'date': date,
        'isPresent': isPresent,
        'attendanceMethod': attendanceMethod.name,
        'markedAt': markedAt?.toIso8601String(),
        'markedBy': markedBy,
        'latitude': latitude,
        'longitude': longitude,
      };

  AttendanceModel copyWith({
    String? id,
    bool? isPresent,
    AttendanceMethod? attendanceMethod,
    DateTime? markedAt,
    String? markedBy,
    double? latitude,
    double? longitude,
  }) {
    return AttendanceModel(
      id: id ?? this.id,
      memberId: memberId,
      busId: busId,
      date: date,
      isPresent: isPresent ?? this.isPresent,
      attendanceMethod: attendanceMethod ?? this.attendanceMethod,
      markedAt: markedAt ?? this.markedAt,
      markedBy: markedBy ?? this.markedBy,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
    );
  }
}
