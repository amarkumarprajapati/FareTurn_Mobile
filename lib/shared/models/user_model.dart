enum UserRole { admin, member }

class UserModel {
  const UserModel({
    required this.id,
    required this.name,
    required this.mobile,
    required this.role,
    required this.busId,
    this.profileImage,
    this.busName,
  });

  final String id;
  final String name;
  final String mobile;
  final UserRole role;
  final String busId;
  final String? profileImage;
  final String? busName;

  bool get isAdmin => role == UserRole.admin;
  bool get isMember => role == UserRole.member;

  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final roleStr = (json['role'] as String? ?? 'rider').toLowerCase();
    return UserModel(
      id: (json['id'] ?? '').toString(),
      name: json['name'] as String? ?? '',
      mobile: (json['phone'] ?? json['mobile'] ?? '').toString(),
      role: roleStr == 'admin' ? UserRole.admin : UserRole.member,
      busId: json['busId'] as String? ?? '',
      profileImage: json['profileImage'] as String?,
      busName: json['busName'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mobile': mobile,
        'role': role.name,
        'busId': busId,
        'profileImage': profileImage,
        'busName': busName,
      };
}
