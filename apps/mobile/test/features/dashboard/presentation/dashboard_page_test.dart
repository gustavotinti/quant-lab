import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/features/auth/domain/app_user.dart';
import 'package:quantlab_app/src/features/auth/presentation/auth_providers.dart';
import 'package:quantlab_app/src/features/copilot/domain/portfolio_repository.dart';
import 'package:quantlab_app/src/features/copilot/presentation/copilot_providers.dart';
import 'package:quantlab_app/src/features/dashboard/domain/dashboard_failure.dart';
import 'package:quantlab_app/src/features/dashboard/domain/dashboard_snapshot.dart';
import 'package:quantlab_app/src/features/dashboard/domain/horizon.dart';
import 'package:quantlab_app/src/features/dashboard/presentation/widgets/disclaimer.dart';
import 'package:quantlab_app/src/features/dashboard/presentation/widgets/order_card.dart';
import 'package:quantlab_app/src/features/dashboard/presentation/widgets/radar_row.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/fixtures.dart';
import '../../../helpers/pump_app.dart';

/// The horizon segment labelled [label] (the scoreboard repeats the labels).
Finder _horizonSegment(String label) => find.descendant(
  of: find.byType(SegmentedButton<Horizon>),
  matching: find.text(label),
);

void main() {
  late DashboardSnapshot snapshot;

  setUpAll(() => snapshot = loadDashboardFixture());

  FakeDashboardRepository loaded() =>
      FakeDashboardRepository(() async => snapshot);

  testWidgets('shows a spinner while the first load is in flight', (
    tester,
  ) async {
    final pending = Completer<DashboardSnapshot>();
    await pumpDashboard(
      tester,
      dashboard: FakeDashboardRepository(() => pending.future),
    );
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('What to do now'), findsNothing);
  });

  testWidgets('shows the error state and recovers with Retry', (tester) async {
    final repo = FakeDashboardRepository(
      () async => throw const DashboardHttpFailure(503),
    );
    await pumpDashboard(tester, dashboard: repo);
    await tester.pumpAndSettle();

    expect(find.text("Couldn't load the dashboard."), findsOneWidget);
    expect(find.text('The server answered with HTTP 503.'), findsOneWidget);
    expect(find.text('What to do now'), findsNothing);

    repo.onFetch = () async => snapshot;
    await tester.tap(find.widgetWithText(FilledButton, 'Retry'));
    await tester.pumpAndSettle();

    expect(repo.calls, 2);
    expect(find.text("Couldn't load the dashboard."), findsNothing);
    expect(find.text('What to do now'), findsOneWidget);
  });

  testWidgets('renders every section from the real contract', (tester) async {
    await pumpDashboard(tester, dashboard: loaded());
    await tester.pumpAndSettle();

    expect(find.textContaining('data through Jul 16, 2026'), findsOneWidget);
    // Macro strip, en_US formatting.
    expect(find.text('SELIC'), findsOneWidget);
    expect(find.text('14.25%'), findsOneWidget);
    expect(find.text('5.07'), findsOneWidget);
    expect(find.text('▼ falling'), findsOneWidget);
    // Orders.
    expect(find.text('What to do now'), findsOneWidget);
    expect(find.text('short term · moderate'), findsOneWidget);
    expect(find.byType(OrderCard), findsNWidgets(11));
    expect(find.text('Polkadot  DOT'), findsOneWidget);
    expect(find.text('62%'), findsWidgets);
    expect(find.text('accuracy'), findsWidgets);
    expect(find.textContaining('Cash/fixed income: 34%'), findsOneWidget);
    // Radar, Copilot, scoreboard, disclaimer.
    expect(find.byType(RadarRow), findsNWidgets(5));
    expect(find.text('Copilot — your eToro account'), findsOneWidget);
    expect(find.text('System scoreboard'), findsOneWidget);
    expect(find.text('11 open — measuring'), findsNWidgets(2));
    expect(find.byType(Disclaimer), findsOneWidget);
    expect(
      find.textContaining('does not guarantee future results'),
      findsOneWidget,
    );
  });

  testWidgets('switching horizon re-ranks the orders', (tester) async {
    await pumpDashboard(tester, dashboard: loaded());
    await tester.pumpAndSettle();

    await tester.tap(_horizonSegment('Long'));
    await tester.pumpAndSettle();

    expect(find.text('long term · moderate'), findsOneWidget);
    expect(find.text('Bitcoin  BTC'), findsOneWidget);
    expect(find.text('Polkadot  DOT'), findsNothing);
    expect(find.byType(OrderCard), findsNWidgets(4));
  });

  testWidgets('switching profile can leave the lab out of the market', (
    tester,
  ) async {
    await pumpDashboard(tester, dashboard: loaded());
    await tester.pumpAndSettle();

    await tester.tap(_horizonSegment('Long'));
    await tester.tap(find.text('Conservative'));
    await tester.pumpAndSettle();

    expect(find.byType(OrderCard), findsNothing);
    expect(
      find.textContaining('the lab would rather stay out than guess'),
      findsOneWidget,
    );
  });

  testWidgets('expanded state stays with the asset, not the list slot', (
    tester,
  ) async {
    await pumpDashboard(tester, dashboard: loaded());
    await tester.pumpAndSettle();

    await tester.tap(find.text('Polkadot  DOT'));
    await tester.pumpAndSettle();
    expect(find.text('CONVICTION'), findsOneWidget);

    await tester.tap(_horizonSegment('Long'));
    await tester.pumpAndSettle();

    // Card #1 is now Bitcoin: a different asset starts collapsed.
    expect(find.text('Bitcoin  BTC'), findsOneWidget);
    expect(find.text('CONVICTION'), findsNothing);
  });

  testWidgets('a failed refresh keeps the data and shows a SnackBar', (
    tester,
  ) async {
    final repo = loaded();
    await pumpDashboard(tester, dashboard: repo);
    await tester.pumpAndSettle();

    repo.onFetch = () async =>
        throw DashboardNetworkFailure(Exception('offline'));
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(repo.calls, 2);
    expect(
      find.textContaining("Couldn't refresh — showing the last data."),
      findsOneWidget,
    );
    expect(find.text('Polkadot  DOT'), findsOneWidget);
  });

  testWidgets('the header Refresh also retries a failed portfolio load', (
    tester,
  ) async {
    final portfolios = FakePortfolioRepository(null)
      ..onFetch = () async => throw PortfolioLoadFailure(Exception('offline'));
    await pumpDashboard(
      tester,
      dashboard: loaded(),
      overrides: [
        firebaseReadyProvider.overrideWith((ref) async => true),
        authRepositoryProvider.overrideWithValue(
          FakeAuthRepository(
            user: const AppUser(uid: 'owner', email: 'owner@example.com'),
          ),
        ),
        portfolioRepositoryProvider.overrideWithValue(portfolios),
      ],
    );
    await tester.pumpAndSettle();
    expect(
      find.text("Couldn't load the portfolio. Refresh to retry."),
      findsOneWidget,
    );

    portfolios.onFetch = () async => samplePortfolio;
    await tester.tap(find.byTooltip('Refresh'));
    await tester.pumpAndSettle();

    expect(portfolios.calls, 2);
    expect(find.textContaining("Couldn't load the portfolio."), findsNothing);
    expect(find.text('Nasdaq 100 · X1'), findsOneWidget);
  });

  testWidgets('on web the Oracle action is replaced by a note', (tester) async {
    await pumpDashboard(tester, dashboard: loaded(), config: webConfig());
    await tester.pumpAndSettle();

    expect(find.text('Oracle — execution plan'), findsNothing);
    expect(
      find.text('Oracle (AI execution plan) runs in the Android app.'),
      findsOneWidget,
    );
  });

  testWidgets('on Android without a key the Oracle is hidden', (tester) async {
    await pumpDashboard(
      tester,
      dashboard: loaded(),
      config: androidConfig(geminiKey: ''),
    );
    await tester.pumpAndSettle();

    expect(find.text('Oracle — execution plan'), findsNothing);
    expect(find.textContaining('runs in the Android app'), findsNothing);
  });
}
