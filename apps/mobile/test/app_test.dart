import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:quantlab_app/src/app.dart';
import 'package:quantlab_app/src/core/config/app_config.dart';
import 'package:quantlab_app/src/core/network/http_client_provider.dart';
import 'package:quantlab_app/src/features/copilot/presentation/copilot_providers.dart';

import 'helpers/fakes.dart';
import 'helpers/fixtures.dart';
import 'helpers/pump_app.dart';

/// End-to-end wiring: real providers and the real HTTP repository, with
/// only the transport replaced by an in-memory MockClient.
void main() {
  testWidgets('boots with default providers and renders the dashboard', (
    tester,
  ) async {
    useTallViewport(tester);
    Uri? requested;
    final client = MockClient((request) async {
      requested = request.url;
      return http.Response.bytes(utf8.encode(readDashboardFixture()), 200);
    });

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(webConfig()),
          httpClientProvider.overrideWithValue(client),
          samplePortfolioRepositoryProvider.overrideWithValue(
            FakePortfolioRepository(samplePortfolio),
          ),
        ],
        child: const QuantLabApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(requested, testDashboardUri);
    expect(find.text('What to do now'), findsOneWidget);
    expect(find.text('Peak Radar'), findsOneWidget);
    expect(find.text('Sample data'), findsOneWidget);
  });
}
