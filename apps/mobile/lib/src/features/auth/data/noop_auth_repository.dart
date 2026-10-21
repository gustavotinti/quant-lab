import '../domain/app_user.dart';
import '../domain/auth_failure.dart';
import '../domain/auth_repository.dart';

/// Used where Firebase is not initialized (the web demo and tests): always
/// signed out, and sign-in reports [AuthUnsupported].
class NoopAuthRepository implements AuthRepository {
  const NoopAuthRepository();

  @override
  Stream<AppUser?> authStateChanges() => Stream<AppUser?>.value(null);

  @override
  Future<void> signIn() => Future.error(const AuthUnsupported());

  @override
  Future<void> signOut() async {}
}
