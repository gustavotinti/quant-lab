import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'features/auth/data/firebase_auth_repository.dart';
import 'features/auth/presentation/auth_providers.dart';
import 'features/copilot/data/firestore_portfolio_repository.dart';
import 'features/copilot/presentation/copilot_providers.dart';

/// Wires Firebase (Auth + Firestore) into the provider graph. Android only:
/// the web demo never initializes Firebase.
///
/// Initialization runs in the background (the provider is async), so the
/// first frame and the public dashboard never wait on it. There is
/// deliberately no timeout: a slow cold start only keeps the Sign-in button
/// disabled a little longer, whereas timing out would resolve to false for
/// good and a later successful init would never reach the auth stream.
List<Override> nativeOverrides() => [
  firebaseReadyProvider.overrideWith((ref) async {
    try {
      await initializeFirebase();
      return true;
    } on Object catch (e) {
      debugPrint('Firebase unavailable; Copilot sign-in disabled: $e');
      return false;
    }
  }),
  authRepositoryProvider.overrideWithValue(const FirebaseAuthRepository()),
  portfolioRepositoryProvider.overrideWithValue(
    const FirestorePortfolioRepository(),
  ),
];
