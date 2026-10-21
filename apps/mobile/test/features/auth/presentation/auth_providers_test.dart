import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/features/auth/domain/app_user.dart';
import 'package:quantlab_app/src/features/auth/presentation/auth_providers.dart';

import '../../../helpers/fakes.dart';

const _owner = AppUser(uid: 'owner', email: 'owner@example.com');

void main() {
  group('authStateProvider is gated on firebaseReadyProvider', () {
    test('Firebase not available: signed out, SDK never touched', () async {
      final auth = FakeAuthRepository(user: _owner);
      final container = ProviderContainer.test(
        overrides: [
          firebaseReadyProvider.overrideWith((ref) async => false),
          authRepositoryProvider.overrideWithValue(auth),
        ],
      );

      final sub = container.listen(authStateProvider, (_, _) {});
      await container.read(authStateProvider.future);

      expect(sub.read(), const AsyncData<AppUser?>(null));
      expect(auth.subscriptions, 0);
      expect(auth.signInCalls, 0);
    });

    test(
      'subscribes only once Firebase is ready, then follows the SDK',
      () async {
        final ready = Completer<bool>();
        final auth = FakeAuthRepository(user: _owner);
        final container = ProviderContainer.test(
          overrides: [
            firebaseReadyProvider.overrideWith((ref) => ready.future),
            authRepositoryProvider.overrideWithValue(auth),
          ],
        );

        final sub = container.listen(authStateProvider, (_, _) {});
        await Future<void>.delayed(Duration.zero);
        expect(sub.read().isLoading, isTrue);
        expect(auth.subscriptions, 0);

        // A slow cold start that eventually succeeds still restores the
        // session: nothing gave up on the way.
        ready.complete(true);
        expect(await container.read(authStateProvider.future), _owner);
        expect(auth.subscriptions, 1);

        // the event crosses the async* / yield* hops, so wait for it rather
        // than assuming a single microtask is enough
        final signedOut = Completer<void>();
        container.listen(authStateProvider, (_, next) {
          if (next.hasValue && next.value == null && !signedOut.isCompleted) {
            signedOut.complete();
          }
        });
        auth.emit(null);
        await signedOut.future.timeout(const Duration(seconds: 2));
        expect(sub.read().value, isNull);
      },
    );

    test('defaults (web, tests) resolve to signed out', () async {
      final container = ProviderContainer.test();
      // Riverpod 3 pauses providers nobody listens to; the app always has a
      // listener (the Copilot section), so the test needs one too.
      container.listen(authStateProvider, (_, _) {});

      expect(await container.read(firebaseReadyProvider.future), isFalse);
      expect(await container.read(authStateProvider.future), isNull);
    });
  });
}
