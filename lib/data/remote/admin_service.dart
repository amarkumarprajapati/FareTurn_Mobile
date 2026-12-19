import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../shared/models/admin_dashboard_model.dart';
import '../../shared/models/user_model.dart';
import '../repositories/admin_repository.dart';

class AdminService implements AdminRepository {
  AdminService({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  @override
  Future<AdminDashboardModel> getDashboard({required String busId}) async {
    final res = await _apiClient.get(
      ApiEndpoints.adminDashboard,
      queryParameters: {'busId': busId},
    );
    final payload = res.data as Map<String, dynamic>;
    final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
    return AdminDashboardModel.fromJson(data);
  }

  // @override
  // Future<bool> startDuty({required String busId}) async {
  //   final res = await _apiClient.post(
  //     ApiEndpoints.startDuty,
  //     data: {'busId': busId},
  //   );
  //   final payload = res.data as Map<String, dynamic>;
  //   final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
  //   return data['isDutyActive'] as bool? ?? true;
  // }

  // @override
  // Future<bool> endDuty({required String busId}) async {
  //   final res = await _apiClient.post(
  //     ApiEndpoints.endDuty,
  //     data: {'busId': busId},
  //   );
  //   final payload = res.data as Map<String, dynamic>;
  //   final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
  //   return data['isDutyActive'] as bool? ?? false;
  // }

  // @override
  // Future<bool> getDutyStatus({required String busId}) async {
  //   final res = await _apiClient.get(
  //     ApiEndpoints.dutyStatus,
  //     queryParameters: {'busId': busId},
  //   );
  //   final payload = res.data as Map<String, dynamic>;
  //   final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
  //   return data['isDutyActive'] as bool? ?? false;
  // }

  @override
  Future<UserModel> getAdminProfile() async {
    final res = await _apiClient.get(ApiEndpoints.adminProfile);
    final payload = res.data as Map<String, dynamic>;
    final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
    return UserModel.fromJson(data);
  }
}
