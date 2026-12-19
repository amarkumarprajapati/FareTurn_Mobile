import '../../shared/models/user_model.dart';

abstract class AuthRepository {
  Future<UserModel> adminLogin({
    required String mobile,
    required String password,
  });

  Future<UserModel> memberLogin({
    required String mobile,
    required String password,
  });

  Future<UserModel> memberRegister({
    required String name,
    required String mobile,
    required String password,
  });

  Future<void> logout();

  Future<String?> refreshToken();

  Future<UserModel?> getCurrentUser();
}
