import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/remote/admin_service.dart';
import '../../data/remote/attendance_service.dart';
import '../../data/remote/auth_service.dart';
import '../../data/remote/location_api_service.dart';
import '../../data/remote/member_service.dart';
import '../../data/remote/remote_payment_service.dart';
import '../../data/repositories/admin_repository.dart';
import '../../data/repositories/attendance_repository.dart';
import '../../data/repositories/auth_repository.dart';
import '../../data/repositories/location_repository.dart';
import '../../data/repositories/member_repository.dart';
import '../../data/repositories/payment_repository.dart';
import '../location/location_provider.dart';
import '../location/location_service.dart';
import '../network/api_client.dart';
import '../payment/upi_intent_service.dart';
import '../storage/secure_storage_service.dart';

final secureStorageProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(),
);

final apiClientProvider = Provider<ApiClient>(
  (ref) => ApiClient(storageService: ref.watch(secureStorageProvider)),
);

final locationProviderService = Provider<LocationProvider>(
  (ref) => GpsLocationProvider(),
);

final upiIntentServiceProvider = Provider<UpiIntentService>(
  (ref) => UpiIntentService(),
);

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthService(
    apiClient: ref.watch(apiClientProvider),
    storageService: ref.watch(secureStorageProvider),
  );
});

final adminRepositoryProvider = Provider<AdminRepository>((ref) {
  return AdminService(apiClient: ref.watch(apiClientProvider));
});

final memberRepositoryProvider = Provider<MemberRepository>((ref) {
  return MemberService(apiClient: ref.watch(apiClientProvider));
});

final attendanceRepositoryProvider = Provider<AttendanceRepository>((ref) {
  return AttendanceService(apiClient: ref.watch(apiClientProvider));
});

final locationRepositoryProvider = Provider<LocationRepository>((ref) {
  return LocationApiService(apiClient: ref.watch(apiClientProvider));
});

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  return RemotePaymentService(
    apiClient: ref.watch(apiClientProvider),
    upiIntentService: ref.watch(upiIntentServiceProvider),
  );
});

final connectivityStreamProvider = StreamProvider<bool>((ref) {
  return Connectivity().onConnectivityChanged.map(
    (results) => results.any((r) => r != ConnectivityResult.none),
  );
});
