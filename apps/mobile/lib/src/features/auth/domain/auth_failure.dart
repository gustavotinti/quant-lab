/// Why a sign-in or sign-out attempt failed.
sealed class AuthFailure implements Exception {
  const AuthFailure();

  /// User-facing explanation; null when nothing should be shown.
  String? get message;
}

/// The user dismissed the account picker. Not an error worth a SnackBar.
final class AuthCancelled extends AuthFailure {
  const AuthCancelled();

  @override
  String? get message => null;
}

/// Sign-in is not available on this platform (e.g. the web demo).
final class AuthUnsupported extends AuthFailure {
  const AuthUnsupported();

  @override
  String get message => 'Sign-in is available in the Android app.';
}

/// Any other problem reported by Google Sign-In or Firebase.
final class AuthError extends AuthFailure {
  const AuthError(this.cause, {this.userMessage});

  final Object cause;
  final String? userMessage;

  @override
  String get message =>
      userMessage ?? 'Sign-in failed. Check your connection and try again.';

  @override
  String toString() => 'AuthError($cause)';
}
