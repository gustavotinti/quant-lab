import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/core/config/app_config.dart';
import 'package:quantlab_app/src/core/theme/app_theme.dart';
import 'package:quantlab_app/src/features/auth/domain/app_user.dart';
import 'package:quantlab_app/src/features/auth/domain/auth_failure.dart';
import 'package:quantlab_app/src/features/auth/presentation/auth_providers.dart';
import 'package:quantlab_app/src/features/copilot/domain/portfolio.dart';
import 'package:quantlab_app/src/features/copilot/presentation/copilot_providers.dart';
import 'package:quantlab_app/src/features/copilot/presentation/copilot_section.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/pump_app.dart';

Future<void> _pumpCopilot(
  WidgetTester tester, {
  required AppConfig config,
  List<Override> overrides = const [],
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config),
        samplePortfolioRepositoryProvider.overrideWithValue(
          FakePortfolioRepository(samplePortfolio),
        ),
        ...overrides,
      ],
      child: MaterialApp(
        theme: buildAppTheme(),
        home: const Scaffold(
          body: SingleChildScrollView(child: CopilotSection()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Simulates Android with Firebase ready and [auth] as the signed-in state.
List<Override> _signedIn(
  FakeAuthRepository auth, {
  Portfolio? portfolio,
  FakePortfolioRepository? portfolios,
}) => [
  firebaseReadyProvider.overrideWith((ref) async => true),
  authRepositoryProvider.overrideWithValue(auth),
  portfolioRepositoryProvider.overrideWithValue(
    portfolios ?? FakePortfolioRepository(portfolio),
  ),
];

const _owner = AppUser(uid: 'owner', email: 'owner@example.com');
const _visitor = AppUser(uid: 'visitor', email: 'visitor@example.com');

const _ownerPortfolio = Portfolio(
  positions: [
    Position(
      name: 'Gold',
      isBuy: false,
      leverage: 2,
      openRate: 100,
      currentRate: 95,
    ),
  ],
);

void main() {
  testWidgets('web: honest note plus a clearly labelled sample portfolio', (
    tester,
  ) async {
    await _pumpCopilot(tester, config: webConfig());

    expect(
      find.text(
        'Copilot sign-in (Google + Firestore) runs in the Android app — '
        'below is a sample portfolio.',
      ),
      findsOneWidget,
    );
    expect(find.text('Sample data'), findsOneWidget);
    expect(find.text('Nasdaq 100 · X1'), findsOneWidget);
    expect(find.text('+10.0%'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsNothing);
    expect(find.text('sign out'), findsNothing);
  });

  testWidgets('android, signed out: offers Google sign-in', (tester) async {
    await _pumpCopilot(
      tester,
      config: androidConfig(),
      overrides: _signedIn(FakeAuthRepository()),
    );

    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(_signInButton(tester).onPressed, isNotNull);
    expect(find.text('Sample data'), findsNothing);
  });

  testWidgets('android: while Firebase starts, sign-in waits (disabled)', (
    tester,
  ) async {
    final starting = Completer<bool>();
    await _pumpCopilot(
      tester,
      config: androidConfig(),
      overrides: [
        firebaseReadyProvider.overrideWith((ref) => starting.future),
        authRepositoryProvider.overrideWithValue(FakeAuthRepository()),
      ],
    );

    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(_signInButton(tester).onPressed, isNull);

    starting.complete(true);
    await tester.pumpAndSettle();

    expect(_signInButton(tester).onPressed, isNotNull);
  });

  testWidgets('android: if Firebase fails to start, says sign-in is '
      'unavailable instead of offering a dead button', (tester) async {
    final auth = FakeAuthRepository();
    await _pumpCopilot(
      tester,
      config: androidConfig(),
      overrides: [
        firebaseReadyProvider.overrideWith((ref) async => false),
        authRepositoryProvider.overrideWithValue(auth),
      ],
    );

    expect(find.text('Sign-in is unavailable right now.'), findsOneWidget);
    expect(find.text('Sign in with Google'), findsNothing);
    expect(auth.subscriptions, 0);
    expect(auth.signInCalls, 0);
  });

  testWidgets('android: a sign-in failure is reported in a SnackBar', (
    tester,
  ) async {
    final auth = FakeAuthRepository(signInError: AuthError(Exception('x')));
    await _pumpCopilot(
      tester,
      config: androidConfig(),
      overrides: _signedIn(auth),
    );

    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();

    expect(auth.signInCalls, 1);
    expect(
      find.text('Sign-in failed. Check your connection and try again.'),
      findsOneWidget,
    );
    expect(find.text('Sign in with Google'), findsOneWidget);
  });

  testWidgets('android: a cancelled sign-in stays silent', (tester) async {
    final auth = FakeAuthRepository(signInError: const AuthCancelled());
    await _pumpCopilot(
      tester,
      config: androidConfig(),
      overrides: _signedIn(auth),
    );

    await tester.tap(find.text('Sign in with Google'));
    await tester.pumpAndSettle();

    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('android, signed in: loads the live portfolio reactively', (
    tester,
  ) async {
    final auth = FakeAuthRepository(user: _owner);
    await _pumpCopilot(
      tester,
      config: androidConfig(),
      overrides: _signedIn(auth, portfolio: _ownerPortfolio),
    );

    expect(find.text('Copilot — eToro · live account'), findsOneWidget);
    expect(find.text('owner@example.com'), findsOneWidget);
    expect(find.text('Gold · X2'), findsOneWidget);
    expect(find.text('+10.0%'), findsOneWidget);
    expect(find.text('Sample data'), findsNothing);
    expect(find.text('sign out'), findsOneWidget);
  });

  testWidgets('android, signed in without access: explains and allows '
      'sign-out', (tester) async {
    final auth = FakeAuthRepository(user: _visitor);
    await _pumpCopilot(
      tester,
      config: androidConfig(),
      overrides: _signedIn(auth),
    );

    expect(find.textContaining('No portfolio access'), findsOneWidget);
    expect(find.text('sign out'), findsOneWidget);
  });

  testWidgets('android: after the owner signs out, the next account never '
      "sees the owner's positions, even while its own load is in flight", (
    tester,
  ) async {
    final auth = FakeAuthRepository(user: _owner);
    final portfolios = FakePortfolioRepository(_ownerPortfolio);
    await _pumpCopilot(
      tester,
      config: androidConfig(),
      overrides: _signedIn(auth, portfolios: portfolios),
    );
    expect(find.text('Gold · X2'), findsOneWidget);

    await tester.tap(find.text('sign out'));
    await tester.pumpAndSettle();
    expect(find.text('Sign in with Google'), findsOneWidget);
    expect(find.text('Gold · X2'), findsNothing);

    // The visitor's Firestore read is still pending.
    final visitorLoad = Completer<Portfolio?>();
    portfolios.onFetch = () => visitorLoad.future;
    auth.emit(_visitor);
    await tester.pump();
    await tester.pump();

    expect(find.text('visitor@example.com'), findsOneWidget);
    expect(find.text('Gold · X2'), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    visitorLoad.complete(null); // permission-denied -> no access
    await tester.pumpAndSettle();

    expect(find.textContaining('No portfolio access'), findsOneWidget);
    expect(find.text('Gold · X2'), findsNothing);
    expect(portfolios.calls, 2);
  });
}

ButtonStyleButton _signInButton(WidgetTester tester) =>
    tester.widget<ButtonStyleButton>(
      find.ancestor(
        of: find.text('Sign in with Google'),
        matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
      ),
    );
