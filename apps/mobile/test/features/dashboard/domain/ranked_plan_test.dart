import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/features/dashboard/domain/dashboard_snapshot.dart';
import 'package:quantlab_app/src/features/dashboard/domain/horizon.dart';
import 'package:quantlab_app/src/features/dashboard/domain/ranked_plan.dart';
import 'package:quantlab_app/src/features/dashboard/domain/risk_profile.dart';

import '../../../helpers/fixtures.dart';

Map<String, Object?> _opportunity(
  String id, {
  bool withRecommendation = true,
}) => {
  'id': id,
  'nome': id.toUpperCase(),
  'score': 50,
  if (withRecommendation)
    'recomendacao': {'acao': 'comprar', 'assertividade': 0.6},
};

/// A one-horizon snapshot whose moderate eToro portfolio is [portfolio].
DashboardSnapshot _snapshot({
  Map<String, Object?>? portfolio,
  List<Map<String, Object?>>? opportunities,
}) => DashboardSnapshot.fromJson({
  'horizontes': {
    'curto': {
      'label': 'Short term',
      'oportunidades': opportunities ?? [_opportunity('a'), _opportunity('b')],
      if (portfolio != null)
        'carteiras': {
          'moderado': {'etoro': portfolio},
        },
    },
  },
});

void main() {
  group('rankOrders', () {
    test('joins the published portfolio with its opportunities, in order', () {
      final plan = rankOrders(
        loadDashboardFixture(),
        Horizon.short,
        RiskProfile.moderate,
      );
      expect(plan.orders, hasLength(11));
      expect(plan.cashPct, closeTo(0.343775, 1e-9));

      final first = plan.orders.first;
      expect(first.name, 'Polkadot');
      expect(first.ticker, 'DOT');
      expect(first.isBuy, isFalse);
      expect(first.weight, closeTo(0.029471, 1e-9));
      expect(first.leverage, 1);
      expect(first.key, 'short-polkadot');
    });

    test('an empty published portfolio is all cash', () {
      final plan = rankOrders(
        loadDashboardFixture(),
        Horizon.long,
        RiskProfile.conservative,
      );
      expect(plan.orders, isEmpty);
      expect(plan.cashPct, 1.0);
    });

    test('a missing portfolio means 100% cash', () {
      final plan = rankOrders(_snapshot(), Horizon.short, RiskProfile.moderate);
      expect(plan.orders, isEmpty);
      expect(plan.cashPct, 1.0);
    });

    test('a missing horizon means 100% cash', () {
      final plan = rankOrders(_snapshot(), Horizon.long, RiskProfile.moderate);
      expect(plan.orders, isEmpty);
      expect(plan.cashPct, 1.0);
    });

    test('skips allocations pointing at unknown ids', () {
      final plan = rankOrders(
        _snapshot(
          portfolio: {
            'caixaPct': 0.5,
            'ordens': [
              {'id': 'ghost', 'peso': 0.2, 'alavancagem': 1},
              {'id': 'b', 'peso': 0.3, 'alavancagem': 2},
            ],
          },
        ),
        Horizon.short,
        RiskProfile.moderate,
      );
      expect(plan.orders.map((o) => o.id), ['b']);
      expect(plan.orders.single.leverage, 2);
      expect(plan.cashPct, 0.5);
    });

    test('skips opportunities without a recommendation', () {
      final plan = rankOrders(
        _snapshot(
          opportunities: [_opportunity('a', withRecommendation: false)],
          portfolio: {
            'ordens': [
              {'id': 'a', 'peso': 0.2},
            ],
          },
        ),
        Horizon.short,
        RiskProfile.moderate,
      );
      expect(plan.orders, isEmpty);
    });

    test('clamps the cash share to [0, 1]', () {
      double cashFor(num published) => rankOrders(
        _snapshot(portfolio: {'caixaPct': published, 'ordens': <Object?>[]}),
        Horizon.short,
        RiskProfile.moderate,
      ).cashPct;

      expect(cashFor(1.7), 1.0);
      expect(cashFor(-0.3), 0.0);
      expect(cashFor(0.25), 0.25);
    });

    test('defaults a missing cash share to 100%', () {
      final plan = rankOrders(
        _snapshot(portfolio: {'ordens': <Object?>[]}),
        Horizon.short,
        RiskProfile.moderate,
      );
      expect(plan.cashPct, 1.0);
    });
  });
}
