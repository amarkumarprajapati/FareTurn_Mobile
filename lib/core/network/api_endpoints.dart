/// Centralized REST API endpoint definitions.
/// All endpoint paths are relative to [AppConfig.apiBaseUrl].
class ApiEndpoints {
  ApiEndpoints._();

  // Authentication
  static const String adminLogin = '/auth/admin/login';
  static const String memberLogin = '/auth/member/login';
  static const String memberRegister = '/auth/member/register';
  static const String logout = '/auth/logout';
  static const String refreshToken = '/auth/refresh';
  static const String me = '/auth/me';

  // Admin
  static const String adminDashboard = '/admin/dashboard';
  static const String adminProfile = '/admin/profile';
  // static const String startDuty = '/admin/duty/start';
  // static const String endDuty = '/admin/duty/end';
  // static const String dutyStatus = '/admin/duty/status';
  static String busMembers(String busId) => '/admin/buses/$busId/members';
  static String busNearbyMembers(String busId) =>
      '/admin/buses/$busId/nearby-members';
  static const String adminLocationUpdate = '/admin/location/update';
  static const String adminLocation = '/admin/location';

  // Members
  static const String members = '/members';
  static String memberDetails(String memberId) => '/members/$memberId';
  static String memberAttendance(String memberId) =>
      '/members/$memberId/attendance';
  static String memberPayments(String memberId) =>
      '/members/$memberId/payments';

  // Attendance
  static const String attendance = '/attendance';
  static const String markAttendance = '/attendance/mark';
  static const String automaticAttendance = '/attendance/automatic-detection';
  static String updateAttendance(String attendanceId) =>
      '/attendance/$attendanceId';
  static const String attendanceSummary = '/attendance/summary';

  // Payments
  // static const String payments = '/payments';
  // static const String paymentsSummary = '/payments/summary';
  // static const String recordPayment = '/payments/record';
  // static const String createUpiRequest = '/payments/create-upi-request';
  // static const String verifyPayment = '/payments/verify';
  // static String paymentDetails(String paymentId) => '/payments/$paymentId';
  // static String memberPaymentsByMember(String memberId) =>
  //     '/payments/member/$memberId';

  // Location
  static const String memberLocationUpdate = '/location/member/update';
  static const String nearbyMembers = '/location/nearby-members';
  static const String locationAdmin = '/location/admin';

  // Settings
  static const String settings = '/settings';
  static const String attendanceRadiusSettings = '/settings/attendance-radius';
}
