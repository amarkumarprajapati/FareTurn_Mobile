import '../../shared/models/attendance_model.dart';
import '../../shared/models/payment_model.dart';
import '../../shared/models/user_model.dart';

abstract class MemberRepository {
  Future<List<UserModel>> getMembers({String? busId});
  Future<UserModel> getMemberDetails(String memberId);
  Future<List<AttendanceModel>> getMemberAttendance(String memberId);
  Future<List<PaymentModel>> getMemberPayments(String memberId);
}
