import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/core/json/json_object.dart';
import 'package:quantlab_app/src/features/dashboard/domain/dashboard_snapshot.dart';
import 'package:quantlab_app/src/features/dashboard/domain/horizon.dart';
import 'package:quantlab_app/src/features/dashboard/domain/macro_snapshot.dart';
import 'package:quantlab_app/src/features/dashboard/domain/opportunity.dart';
import 'package:quantlab_app/src/features/dashboard/domain/radar_signal.dart';
import 'package:quantlab_app/src/features/dashboard/domain/risk_profile.dart';

import '../../../helpers/fixtures.dart';

void main() {
  group('DashboardSnapshot.fromJson with the real published contract', () {
    late DashboardSnapshot snapshot;

    setUpAll(() => snapshot = loadDashboardFixture());

    test('reads the header dates', () {
      expect(snapshot.lastObservation, DateTime(2026, 7, 16));
      expect(snapshot.generatedAt, isNotNull);
    });

    test('reads the macro strip', () {
      final macro = snapshot.macro!;
      expect(macro.selic, 14.25);
      expect(macro.selicTrend, Trend.falling);
      expect(macro.inflationTrend, Trend.rising);
      expect(macro.cpi12m, closeTo(0.046413, 1e-9));
      expect(macro.realRate, closeTo(0.091825, 1e-9));
      expect(macro.usdBrl, closeTo(5.0727, 1e-9));
      expect(macro.strongUsd, isTrue);
    });

    test('reads every horizon with its eToro model portfolios', () {
      expect(snapshot.horizons.keys, containsAll(Horizon.values));
      final short = snapshot.horizons[Horizon.short]!;
      expect(short.label, 'Short term');
      expect(short.portfolios.keys, containsAll(RiskProfile.values));
      expect(
        short.portfolios[RiskProfile.moderate]!.cashPct,
        closeTo(0.343775, 1e-9),
      );
      expect(
        short.portfolios[RiskProfile.moderate]!.allocations,
        hasLength(11),
      );
    });

    test('reads opportunities and their recommendation', () {
      final polkadot = snapshot.horizons[Horizon.short]!.opportunities
          .firstWhere((o) => o.id == 'polkadot');
      expect(polkadot.name, 'Polkadot');
      expect(polkadot.ticker, 'DOT');
      final rec = polkadot.recommendation!;
      expect(rec.action, TradeAction.sell);
      expect(rec.accuracy, closeTo(0.617647, 1e-9));
      expect(rec.returnWindow, isNotEmpty);
    });

    test('reads the Peak Radar', () {
      expect(snapshot.radar, hasLength(5));
      final first = snapshot.radar.first;
      expect(first.name, 'Nikkei 225 (Japan)');
      expect(first.kind, RadarKind.bottom);
      expect(first.probability, 0.75);
      expect(first.sampleSize, 16);
      expect(snapshot.radar.where((r) => r.kind == RadarKind.top), isNotEmpty);
    });

    test('reads the scoreboard', () {
      final board = snapshot.scoreboard!;
      expect(board.totalSignals, 26);
      expect(board.totalClosed, 0);
      expect(board.byHorizon[Horizon.short]!.open, 11);
      expect(board.byHorizon[Horizon.short]!.hitRate, isNull);
    });
  });

  group('DashboardSnapshot.fromJson with malformed input', () {
    test('rejects a non-object document', () {
      expect(
        () => DashboardSnapshot.fromJson(const <Object?>[]),
        throwsA(isA<JsonContractException>()),
      );
    });

    test('rejects a section of the wrong type', () {
      expect(
        () => DashboardSnapshot.fromJson(const {'horizontes': <Object?>[]}),
        throwsA(isA<JsonContractException>()),
      );
    });

    test('rejects an opportunity without an id and reports where', () {
      expect(
        () => DashboardSnapshot.fromJson(const {
          'horizontes': {
            'curto': {
              'oportunidades': [
                {'nome': 'No id'},
              ],
            },
          },
        }),
        throwsA(
          isA<JsonContractException>().having(
            (e) => e.path,
            'path',
            r'$.horizontes.curto.oportunidades[0].id',
          ),
        ),
      );
    });

    test('rejects a number field holding a string', () {
      expect(
        () => DashboardSnapshot.fromJson(const {
          'macro': {'selic': 'high'},
          'horizontes': <String, Object?>{},
        }),
        throwsA(isA<JsonContractException>()),
      );
    });

    test('tolerates absent optional sections', () {
      final snapshot = DashboardSnapshot.fromJson(const <String, Object?>{});
      expect(snapshot.horizons, isEmpty);
      expect(snapshot.radar, isEmpty);
      expect(snapshot.macro, isNull);
      expect(snapshot.scoreboard, isNull);
      expect(snapshot.horizonLabel(Horizon.long), 'Long');
    });
  });

  group('geradoEm timestamp forms', () {
    DateTime? generatedAt(String raw) =>
        DashboardSnapshot.fromJson({'geradoEm': raw}).generatedAt;

    final instant = DateTime.utc(2026, 7, 19, 20, 57, 43, 414, 340);

    test("reads the UTC 'Z' form as that instant", () {
      final parsed = generatedAt('2026-07-19T20:57:43.414340Z')!;
      expect(parsed.isUtc, isTrue);
      expect(parsed, instant);
    });

    test("reads the '+00:00' offset form as the same instant", () {
      final parsed = generatedAt('2026-07-19T20:57:43.414340+00:00')!;
      expect(parsed.isUtc, isTrue);
      expect(parsed, instant);
    });

    test('reads a non-UTC offset by converting to UTC', () {
      expect(generatedAt('2026-07-19T17:57:43.414340-03:00'), instant);
    });

    test('reads the naive form (current pipeline output) as local time', () {
      final parsed = generatedAt('2026-07-19T20:57:43.414340')!;
      expect(parsed.isUtc, isFalse);
      expect(parsed, DateTime(2026, 7, 19, 20, 57, 43, 414, 340));
    });

    test('an unparseable value is treated as absent, not fatal', () {
      expect(generatedAt('yesterday'), isNull);
    });
  });
}
