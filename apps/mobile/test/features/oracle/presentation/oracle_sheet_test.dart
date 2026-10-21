import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/core/theme/app_theme.dart';
import 'package:quantlab_app/src/features/oracle/domain/oracle_failure.dart';
import 'package:quantlab_app/src/features/oracle/presentation/oracle_providers.dart';
import 'package:quantlab_app/src/features/oracle/presentation/oracle_sheet.dart';

import '../../../helpers/fakes.dart';
import '../../../helpers/fixtures.dart';
import '../../../helpers/pump_app.dart';

void main() {
  testWidgets('the request fires exactly once across parent rebuilds', (
    tester,
  ) async {
    final oracle = FakeOracleRepository((_) async => '1. Search DOT -> SELL');
    final rebuild = ValueNotifier<int>(0);
    addTearDown(rebuild.dispose);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [oracleRepositoryProvider.overrideWithValue(oracle)],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: ValueListenableBuilder<int>(
              valueListenable: rebuild,
              // A fresh OracleSheet widget on every rebuild, like a bottom
              // sheet's builder produces on drag or hover.
              builder: (context, value, _) => Padding(
                padding: EdgeInsets.all(value.toDouble()),
                child: const OracleSheet(prompt: 'plan please'),
              ),
            ),
          ),
        ),
      ),
    );
    for (var i = 1; i <= 5; i++) {
      rebuild.value = i;
      await tester.pump();
    }
    await tester.pumpAndSettle();

    expect(oracle.calls, 1);
    expect(oracle.prompts.single, 'plan please');
    expect(find.text('1. Search DOT -> SELL'), findsOneWidget);
  });

  testWidgets('the request fires once when the modal sheet rebuilds', (
    tester,
  ) async {
    final oracle = FakeOracleRepository((_) async => 'the plan');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [oracleRepositoryProvider.overrideWithValue(oracle)],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showOracleSheet(context, prompt: 'p'),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    // Resizing rebuilds the route and re-runs the sheet's builder.
    for (final width in [900.0, 700.0, 800.0]) {
      tester.view.physicalSize = Size(width * 3, 1800);
      await tester.pumpAndSettle();
    }
    addTearDown(tester.view.reset);

    expect(oracle.calls, 1);
    expect(find.text('the plan'), findsOneWidget);
  });

  testWidgets('a failure shows a friendly message and Retry refires once', (
    tester,
  ) async {
    var attempt = 0;
    final oracle = FakeOracleRepository((_) async {
      attempt++;
      if (attempt == 1) throw const OracleHttpFailure(429, detail: 'RAW');
      return 'recovered plan';
    });
    await tester.pumpWidget(
      ProviderScope(
        overrides: [oracleRepositoryProvider.overrideWithValue(oracle)],
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: OracleSheet(prompt: 'p')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('The Oracle is busy right now. Try again in a minute.'),
      findsOneWidget,
    );
    expect(find.textContaining('RAW'), findsNothing);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(oracle.calls, 2);
    expect(find.text('recovered plan'), findsOneWidget);
  });

  testWidgets('the dashboard action opens the sheet with the ranked plan', (
    tester,
  ) async {
    final oracle = FakeOracleRepository((_) async => 'plan text');
    await pumpDashboard(
      tester,
      dashboard: FakeDashboardRepository(() async => loadDashboardFixture()),
      overrides: [oracleRepositoryProvider.overrideWithValue(oracle)],
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Oracle — execution plan'));
    await tester.pumpAndSettle();

    expect(oracle.calls, 1);
    expect(oracle.prompts.single, contains('HORIZON: Short term'));
    expect(find.text('plan text'), findsOneWidget);
  });
}
