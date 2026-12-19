import '../../shared/models/attendance_model.dart';

abstract class AttendanceRepository {
  Future<List<AttendanceModel>> getAttendanceByDate({
    required String date,
    required String busId,
  });

  Future<AttendanceModel> markPresent({
    required String memberId,
    required String busId,
    required String date,
    required String markedBy,
  });

  Future<AttendanceModel> markAbsent({
    required String memberId,
    required String busId,
    required String date,
    required String markedBy,
  });

  Future<AttendanceModel> markAutomaticAttendance({
    required String memberId,
    required String busId,
    required String date,
    required double latitude,
    required double longitude,
  });

  Future<AttendanceModel> updateAttendance({
    required String attendanceId,
    required bool isPresent,
    required String markedBy,
  });

  Future<Map<String, int>> getAttendanceSummary({
    required String date,
    required String busId,
  });
}
