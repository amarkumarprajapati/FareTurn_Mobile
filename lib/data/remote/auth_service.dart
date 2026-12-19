import '../../core/network/api_client.dart';
import '../../core/network/api_endpoints.dart';
import '../../core/storage/secure_storage_service.dart';
import '../../shared/models/user_model.dart';
import '../repositories/auth_repository.dart';

class AuthService implements AuthRepository {
  AuthService({
    required ApiClient apiClient,
    required SecureStorageService storageService,
  }) : _apiClient = apiClient,
       _storageService = storageService;

  final ApiClient _apiClient;
  final SecureStorageService _storageService;

  @override
  Future<UserModel> adminLogin({
    required String mobile,
    required String password,
  }) async {
    final res = await _apiClient.post(
      ApiEndpoints.adminLogin,
      data: {'phone': mobile.trim(), 'password': password},
    );
    final payload = res.data as Map<String, dynamic>;
    final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
    await _storageService.saveTokens(
      accessToken: (data['token'] ?? data['accessToken'] ?? '').toString(),
      refreshToken: (data['refreshToken'] ?? data['token'] ?? '').toString(),
    );
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    await _storageService.saveSessionMeta(
      userId: user.id,
      role: user.role.name,
    );
    return user;
  }

  @override
  Future<UserModel> memberRegister({
    required String name,
    required String mobile,
    required String password,
  }) async {
    final res = await _apiClient.post(
      ApiEndpoints.memberRegister,
      data: {'name': name.trim(), 'phone': mobile.trim(), 'password': password},
    );
    final payload = res.data as Map<String, dynamic>;
    final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
    return UserModel.fromJson(data);
  }

  @override
  Future<UserModel> memberLogin({
    required String mobile,
    required String password,
  }) async {
    final res = await _apiClient.post(
      ApiEndpoints.memberLogin,
      data: {'phone': mobile.trim(), 'password': password},
    );
    final payload = res.data as Map<String, dynamic>;
    final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
    await _storageService.saveTokens(
      accessToken: (data['token'] ?? data['accessToken'] ?? '').toString(),
      refreshToken: (data['refreshToken'] ?? data['token'] ?? '').toString(),
    );
    final user = UserModel.fromJson(data['user'] as Map<String, dynamic>);
    await _storageService.saveSessionMeta(
      userId: user.id,
      role: user.role.name,
    );
    return user;
  }

  @override
  Future<void> logout() async {
    try {
      await _apiClient.post(ApiEndpoints.logout);
    } finally {
      await _storageService.clearAll();
    }
  }

  @override
  Future<String?> refreshToken() async {
    final refresh = await _storageService.getRefreshToken();
    if (refresh == null || refresh.isEmpty) return null;
    final res = await _apiClient.post(
      ApiEndpoints.refreshToken,
      data: {'refreshToken': refresh},
    );
    final payload = res.data as Map<String, dynamic>;
    final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
    final newAccess = data['accessToken'] as String?;
    if (newAccess != null) {
      await _storageService.saveTokens(
        accessToken: newAccess,
        refreshToken: data['refreshToken'] as String? ?? refresh,
      );
    }
    return newAccess;
  }

  @override
  Future<UserModel?> getCurrentUser() async {
    final token = await _storageService.getAccessToken();
    if (token == null || token.isEmpty) return null;
    final res = await _apiClient.get(ApiEndpoints.me);
    final payload = res.data as Map<String, dynamic>;
    final data = (payload['data'] as Map<String, dynamic>?) ?? payload;
    return UserModel.fromJson(data);
  }
}
