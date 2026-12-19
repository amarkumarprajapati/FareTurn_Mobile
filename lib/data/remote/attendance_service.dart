import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../shared/models/attendance_model.dart';
import '../repositories/attendance_repository.dart';

class AttendanceService implements AttendanceRepository {
  AttendanceService({required ApiClient apiClient}) : _apiClient = apiClient;

  final ApiClient _apiClient;

  @override
  Future<List<AttendanceModel>> getAttendanceByDate({
    required String date,
    required String busId,
  }) async {
    final res = await _apiClient.get(
      ApiEndpoints.attendance,
      queryParameters: {
        'date': date,
        if (busId.isNotEmpty) 'busId': busId,
      },
    );
    final payload = res.data as Map<String, dynamic>;
    final list = (payload['attendance'] as List<dynamic>?) ??
        (payload['data'] as List<dynamic>?) ??
        [];
    return list
        .map((e) => AttendanceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  @override
  Future<AttendanceModel> markPresent({
    required String memberId,
    required String busId,
    required String date,
    required String markedBy,
  }) async {
    final res = await _apiClient.post(
      ApiEndpoints.markAttendance,
      data: {
        'memberId': int.tryParse(memberId) ?? memberId,
        'date': date,
        'present': true,
      },
    );
    final payload = res.data as Map<String, dynamic>;
    return AttendanceModel.fromJson(
      (payload['data'] as Map<String, dynamic>?) ?? payload,
    );
  }

  @override
  Future<AttendanceModel> markAbsent({
    required String memberId,
    required String busId,
    required String date,
    required String markedBy,
  }) async {
    final res = await _apiClient.post(
      ApiEndpoints.markAttendance,
      data: {
        'memberId': int.tryParse(memberId) ?? memberId,
        'date': date,
        'present': false,
      },
    );
    final payload = res.data as Map<String, dynamic>;
    return AttendanceModel.fromJson(
      (payload['data'] as Map<String, dynamic>?) ?? payload,
    );
  }

  @override
  Future<AttendanceModel> markAutomaticAttendance({
    required String memberId,
    required String busId,
    required String date,
    required double latitude,
    required double longitude,
  }) async {
    final res = await _apiClient.post(
      ApiEndpoints.automaticAttendance,
      data: {
        'memberId': memberId,
        'busId': busId,
        'date': date,
        'latitude': latitude,
        'longitude': longitude,
      },
    );
    final payload = res.data as Map<String, dynamic>;
    return AttendanceModel.fromJson(
      (payload['data'] as Map<String, dynamic>?) ?? payload,
    );
  }

  @override
  Future<AttendanceModel> updateAttendance({
    required String attendanceId,
    required bool isPresent,
    required String markedBy,
  }) async {
    final res = await _apiClient.patch(
      ApiEndpoints.updateAttendance(attendanceId),
      data: {'isPresent': isPresent, 'markedBy': markedBy},
    );
    final payload = res.data as Map<String, dynamic>;
    return AttendanceModel.fromJson(
      (payload['data'] as Map<String, dynamic>?) ?? payload,
    );
  }

  @override
  Future<Map<String, int>> getAttendanceSummary({
    required String date,
    required String busId,
  }) async {
    final res = await _apiClient.get(
      ApiEndpoints.attendanceSummary,
      queryParameters: {'date': date, 'busId': busId},
    );
    final payload = res.data as Map<String, dynamic>;
    final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
    return {
      'total': data['total'] as int? ?? 0,
      'present': data['present'] as int? ?? 0,
      'absent': data['absent'] as int? ?? 0,
    };
  }
}
