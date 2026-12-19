/// Application-wide configuration and feature flags.
class AppConfig {
  AppConfig._();

  static const String appName = 'FareTurn';
  static const String appTagline = 'Smart Bus Attendance & UPI Fee Management';
  static const String websiteUrl = 'https://fareturn.online';

  /// Switch between mock repositories (true) and real remote APIs (false).
  static const bool useMockData = false;

  /// Configurable REST API base URL.
  static const String apiBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://fareturn.online/v1',
  );

  /// Default proximity radius in metres for automatic attendance estimation.
  static const double defaultAttendanceRadiusMeters = 10.0;

  /// Maximum distance in metres for members to be visible to the admin.
  static const double adminMapVisibilityRadiusMeters = 1000.0;

  /// Default minimum GPS accuracy threshold in metres.
  static const double defaultMinimumAccuracyMeters = 25.0;

  /// Default maximum age of a member's location update in seconds.
  static const int defaultLocationFreshnessSeconds = 60;

  /// Cooldown in seconds before re-attempting automatic attendance for a member.
  static const int attendanceDetectionCooldownSeconds = 30;

  /// Fixed daily bus fee in INR.
  static const double busFeeAmountInr = 20;

  /// Configurable receiving UPI ID (merchant/operator VPA).
  static const String receivingUpiId = 'sagar8692090524-1@okhdfcbank';
  static const String receivingUpiName = 'FareTurn';
  static const String paymentNote = 'Bus Fee';

  /// OpenStreetMap standard tile URL template.
  /// Note: For high-volume production, configure a dedicated tile provider.
  static const String osmTileUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const String osmUserAgentPackageName = 'com.busconnect.bus_connect';
}
