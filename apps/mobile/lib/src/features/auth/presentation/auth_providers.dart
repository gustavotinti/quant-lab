import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/noop_auth_repository.dart';
import '../domain/app_user.dart';
import '../domain/auth_repository.dart';

/// Resolves to true once Firebase is initialized on this platform.
///
/// Defaults to false (web demo, tests). The Android bootstrap overrides it
/// with the real initialization.
final firebaseReadyProvider = FutureProvider<bool>((ref) => false);

/// Defaults to [NoopAuthRepository]; overridden on Android.
final authRepositoryProvider = Provider<AuthRepository>(
  (ref) => const NoopAuthRepository(),
);

/// Reactive auth state. Only subscribes to the SDK after Firebase is ready,
/// so a returning user is picked up as soon as the session is restored.
final authStateProvider = StreamProvider<AppUser?>((ref) async* {
  final ready = await ref.watch(firebaseReadyProvider.future);
  if (!ready) {
    yield null;
    return;
  }
  yield* ref.watch(authRepositoryProvider).authStateChanges();
});
