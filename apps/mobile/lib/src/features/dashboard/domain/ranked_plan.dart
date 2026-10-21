import 'package:meta/meta.dart';

import 'dashboard_snapshot.dart';
import 'horizon.dart';
import 'opportunity.dart';
import 'risk_profile.dart';

/// An opportunity joined with the size the pipeline gave it in the model
/// portfolio. Read-only guidance: the app never executes it.
@immutable
class Order {
  const Order({
    required this.horizon,
    required this.opportunity,
    required this.recommendation,
    required this.weight,
    required this.leverage,
  });

  final Horizon horizon;
  final Opportunity opportunity;
  final Recommendation recommendation;

  /// Share of capital, as a ratio.
  final double weight;
  final int leverage;

  String get id => opportunity.id;
  String get name => opportunity.name;
  String? get ticker => opportunity.ticker;
  bool get isBuy => recommendation.action == TradeAction.buy;

  /// Stable identity across rebuilds: the same asset on another horizon is
  /// a different card.
  String get key => '${horizon.name}-$id';
}

/// The ranked orders for one horizon/profile plus the share left in cash.
@immutable
class RankedPlan {
  const RankedPlan({required this.orders, required this.cashPct});

  /// No model portfolio published: stay 100% in cash.
  static const allCash = RankedPlan(orders: [], cashPct: 1);

  final List<Order> orders;

  /// Share in cash / fixed income, clamped to [0, 1].
  final double cashPct;
}

/// Joins the model portfolio the pipeline sized for [horizon] and [profile]
/// with its opportunities, keeping the portfolio's order.
///
/// - No portfolio for the combination -> [RankedPlan.allCash].
/// - Allocations pointing at unknown ids (or at opportunities without a
///   recommendation) are skipped.
/// - The published cash share is clamped to [0, 1].
///
/// No sizing rule lives here: weights and leverage come from the pipeline.
RankedPlan rankOrders(
  DashboardSnapshot snapshot,
  Horizon horizon,
  RiskProfile profile,
) {
  final data = snapshot.horizons[horizon];
  final portfolio = data?.portfolios[profile];
  if (data == null || portfolio == null) return RankedPlan.allCash;

  final byId = {for (final o in data.opportunities) o.id: o};
  return RankedPlan(
    orders: [
      for (final a in portfolio.allocations)
        if (byId[a.opportunityId] case final Opportunity o?)
          if (o.recommendation case final Recommendation rec?)
            Order(
              horizon: horizon,
              opportunity: o,
              recommendation: rec,
              weight: a.weight,
              leverage: a.leverage,
            ),
    ],
    cashPct: portfolio.cashPct.clamp(0, 1).toDouble(),
  );
}
