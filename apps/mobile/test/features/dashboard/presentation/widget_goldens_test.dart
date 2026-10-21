import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/core/theme/app_theme.dart';
import 'package:quantlab_app/src/features/dashboard/domain/dashboard_snapshot.dart';
import 'package:quantlab_app/src/features/dashboard/domain/horizon.dart';
import 'package:quantlab_app/src/features/dashboard/domain/radar_signal.dart';
import 'package:quantlab_app/src/features/dashboard/domain/ranked_plan.dart';
import 'package:quantlab_app/src/features/dashboard/domain/risk_profile.dart';
import 'package:quantlab_app/src/features/dashboard/presentation/widgets/order_card.dart';
import 'package:quantlab_app/src/features/dashboard/presentation/widgets/radar_row.dart';
import 'package:quantlab_app/src/features/dashboard/presentation/widgets/scoreboard_box.dart';

import '../../../helpers/fixtures.dart';

/// Visual regression tests for the three data-dense widgets, rendered from
/// the real published contract with the app theme.
///
/// The reference images are recorded on Linux by CI (antialiasing differs
/// per OS, so Windows/macOS runs skip them). After an intended visual change,
/// run the "Update goldens" workflow and commit its artifact.
/// Goldens only compare on the OS they were recorded on (Linux, in CI).
final bool _skipGoldens = !Platform.isLinux;

void main() {
  late DashboardSnapshot snapshot;

  setUpAll(() => snapshot = loadDashboardFixture());

  Future<void> pumpGolden(
    WidgetTester tester,
    Widget child, {
    double width = 400,
  }) async {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: buildAppTheme(),
        // Unbounded height, like the dashboard's ListView; the capture
        // includes the page background because the cards are translucent.
        home: Scaffold(
          body: SingleChildScrollView(
            child: Builder(
              builder: (context) => RepaintBoundary(
                key: const Key('golden'),
                child: ColoredBox(
                  color: Theme.of(context).scaffoldBackgroundColor,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder golden() => find.byKey(const Key('golden'));

  Order firstOrder() =>
      rankOrders(snapshot, Horizon.short, RiskProfile.moderate).orders.first;

  testWidgets('OrderCard, collapsed', skip: _skipGoldens, (tester) async {
    await pumpGolden(tester, OrderCard(rank: 1, order: firstOrder()));

    await expectLater(
      golden(),
      matchesGoldenFile('goldens/order_card_collapsed.png'),
    );
  });

  testWidgets('OrderCard, expanded', skip: _skipGoldens, (tester) async {
    final order = firstOrder();
    await pumpGolden(tester, OrderCard(rank: 1, order: order));
    await tester.tap(find.byType(OrderCard));
    await tester.pumpAndSettle();

    await expectLater(
      golden(),
      matchesGoldenFile('goldens/order_card_expanded.png'),
    );
  });

  testWidgets('RadarRow, top and bottom readings', skip: _skipGoldens, (
    tester,
  ) async {
    RadarSignal firstOf(RadarKind kind) =>
        snapshot.radar.firstWhere((s) => s.kind == kind);

    await pumpGolden(
      tester,
      Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RadarRow(signal: firstOf(RadarKind.top)),
          RadarRow(signal: firstOf(RadarKind.bottom)),
        ],
      ),
    );

    await expectLater(golden(), matchesGoldenFile('goldens/radar_rows.png'));
  });

  testWidgets('ScoreboardBox', skip: _skipGoldens, (tester) async {
    await pumpGolden(tester, ScoreboardBox(scoreboard: snapshot.scoreboard!));

    await expectLater(golden(), matchesGoldenFile('goldens/scoreboard.png'));
  });
}
