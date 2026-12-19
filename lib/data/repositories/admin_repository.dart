import '../../shared/models/admin_dashboard_model.dart';
import '../../shared/models/user_model.dart';

abstract class AdminRepository {
  Future<AdminDashboardModel> getDashboard({required String busId});
  // Future<bool> startDuty({required String busId});
  // Future<bool> endDuty({required String busId});
  // Future<bool> getDutyStatus({required String busId});
  Future<UserModel> getAdminProfile();
}
