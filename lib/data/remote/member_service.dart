import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../shared/models/attendance_model.dart';
import '../../shared/models/payment_model.dart';
import '../../shared/models/user_model.dart';
import '../repositories/member_repository.dart';

class MemberService implements MemberRepository {
  MemberService({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  @override
  Future<List<UserModel>> getMembers({String? busId}) async {
    final res = await _apiClient.get(
      busId != null ? ApiEndpoints.busMembers(busId) : ApiEndpoints.members,
    );
    final payload = res.data as Map<String, dynamic>;
    final list = (payload['members'] as List<dynamic>?) ??
        (payload['data'] as List<dynamic>?) ??
        [];
    return list
        .map((e) => UserModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<UserModel> getMemberDetails(String memberId) async {
    final res = await _apiClient.get(ApiEndpoints.memberDetails(memberId));
    final payload = res.data as Map<String, dynamic>;
    final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
    return UserModel.fromJson(data);
  }

  @override
  Future<List<AttendanceModel>> getMemberAttendance(String memberId) async {
    final res = await _apiClient.get(ApiEndpoints.memberAttendance(memberId));
    final payload = res.data as Map<String, dynamic>;
    final list = (payload['attendance'] as List<dynamic>?) ??
        (payload['data'] as List<dynamic>?) ??
        [];
    return list
        .map((e) => AttendanceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<List<PaymentModel>> getMemberPayments(String memberId) async {
    final res = await _apiClient.get(ApiEndpoints.memberPayments(memberId));
    final payload = res.data as Map<String, dynamic>;
    final list = (payload['payments'] as List<dynamic>?) ??
        (payload['data'] as List<dynamic>?) ??
        [];
    return list
        .map((e) => PaymentModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
