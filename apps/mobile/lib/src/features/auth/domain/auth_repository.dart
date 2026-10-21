import 'app_user.dart';

/// Authentication port. The app works fully signed out; signing in only
/// unlocks the owner's read-only Copilot.
abstract interface class AuthRepository {
  /// Emits the current user (or null) and every subsequent change.
  Stream<AppUser?> authStateChanges();

  /// Throws an `AuthFailure` when sign-in does not complete.
  Future<void> signIn();

  /// Throws an `AuthFailure` when sign-out does not complete.
  Future<void> signOut();
}
