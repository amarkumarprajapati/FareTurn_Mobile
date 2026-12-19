class AdminDashboardModel {
  const AdminDashboardModel({
    required this.totalMembers,
    required this.presentMembers,
    required this.absentMembers,
    required this.paidMembers,
    required this.pendingPayments,
    required this.totalCollection,
  });

  final int totalMembers;
  final int presentMembers;
  final int absentMembers;
  final int paidMembers;
  final int pendingPayments;
  final double totalCollection;

  factory AdminDashboardModel.fromJson(Map<String, dynamic> json) =>
      AdminDashboardModel(
        totalMembers: json['totalMembers'] as int? ?? 0,
        presentMembers: json['presentMembers'] as int? ?? 0,
        absentMembers: json['absentMembers'] as int? ?? 0,
        paidMembers: json['paidMembers'] as int? ?? 0,
        pendingPayments: json['pendingPayments'] as int? ?? 0,
        totalCollection: (json['totalCollection'] as num?)?.toDouble() ?? 0.0,
      );

  Map<String, dynamic> toJson() => {
        'totalMembers': totalMembers,
        'presentMembers': presentMembers,
        'absentMembers': absentMembers,
        'paidMembers': paidMembers,
        'pendingPayments': pendingPayments,
        'totalCollection': totalCollection,
      };
}
