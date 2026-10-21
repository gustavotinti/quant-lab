import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/core/config/app_config.dart';
import 'package:quantlab_app/src/core/theme/app_theme.dart';
import 'package:quantlab_app/src/features/copilot/domain/portfolio.dart';
import 'package:quantlab_app/src/features/copilot/presentation/copilot_providers.dart';
import 'package:quantlab_app/src/features/dashboard/presentation/dashboard_page.dart';
import 'package:quantlab_app/src/features/dashboard/presentation/dashboard_providers.dart';

import 'fakes.dart';

final testDashboardUri = Uri.parse('https://example.test/data/dashboard.json');

AppConfig androidConfig({String geminiKey = 'test-key'}) => AppConfig(
  isWeb: false,
  geminiApiKey: geminiKey,
  dashboardUri: testDashboardUri,
);

AppConfig webConfig() =>
    AppConfig(isWeb: true, geminiApiKey: '', dashboardUri: testDashboardUri);

const samplePortfolio = Portfolio(
  isSample: true,
  positions: [
    Position(
      name: 'Nasdaq 100',
      isBuy: true,
      leverage: 1,
      openRate: 100,
      currentRate: 110,
    ),
  ],
);

/// A tall viewport so the whole (lazy) ListView is laid out at once.
void useTallViewport(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 12000);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

/// Pumps [DashboardPage] with fake repositories. Nothing here touches
/// Firebase or the network.
Future<void> pumpDashboard(
  WidgetTester tester, {
  required FakeDashboardRepository dashboard,
  AppConfig? config,
  List<Override> overrides = const [],
}) async {
  useTallViewport(tester);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(config ?? androidConfig()),
        dashboardRepositoryProvider.overrideWithValue(dashboard),
        samplePortfolioRepositoryProvider.overrideWithValue(
          FakePortfolioRepository(samplePortfolio),
        ),
        ...overrides,
      ],
      child: MaterialApp(theme: buildAppTheme(), home: const DashboardPage()),
    ),
  );
}
