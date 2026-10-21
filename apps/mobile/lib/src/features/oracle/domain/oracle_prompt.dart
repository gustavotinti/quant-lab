import 'dart:convert';

import '../../dashboard/domain/dashboard_snapshot.dart';
import '../../dashboard/domain/horizon.dart';
import '../../dashboard/domain/ranked_plan.dart';
import '../../dashboard/domain/risk_profile.dart';

/// System instruction: the Oracle only restates the pipeline's numbers as
/// manual steps and never invents prices or news.
const oracleSystemInstruction =
    'You are the QuantLab ORACLE giving execution instructions for '
    'eToro. Answer in English, lean plain text (no heavy markdown), '
    'imperative: for each order provided, one numbered step '
    '"Search {ticker} -> BUY/SELL -> amount -> leverage -> SL -> TP". '
    'Use ONLY the numbers provided; never invent prices or news. '
    'Signals are from daily closes - no intraday promises. Cite the '
    'real scoreboard when relevant and never promise above it. End '
    'with 1 risk-warning line. ~250 words.';

/// Maximum number of orders sent to the model.
const oracleMaxOrders = 6;

/// Builds the user prompt from the same data the dashboard shows.
String buildOraclePrompt({
  required DashboardSnapshot snapshot,
  required Horizon horizon,
  required RiskProfile profile,
  required RankedPlan plan,
}) {
  final orders = [
    for (final o in plan.orders.take(oracleMaxOrders))
      {
        'asset': o.name,
        'ticker': o.ticker,
        'action': o.isBuy ? 'buy' : 'sell',
        'accuracyPct': (o.recommendation.accuracy * 100).round(),
        'weightPct': (o.weight * 100).toStringAsFixed(1),
        'leverage': 'X${o.leverage}',
        'expectedReturnPct': ((o.recommendation.expectedReturn ?? 0) * 100)
            .toStringAsFixed(1),
        'window': o.recommendation.returnWindow,
        'exitTrigger': o.recommendation.exitTrigger,
      },
  ];
  return 'HORIZON: ${snapshot.horizonLabel(horizon)} · '
      'PROFILE: ${profile.label}.\n'
      'SUGGESTED CASH: ${(plan.cashPct * 100).round()}%.\n'
      'MACRO: ${json.encode(snapshot.macro?.toPromptJson())}\n'
      'APPROVED ORDERS: ${json.encode(orders)}\n'
      'REAL SCOREBOARD: ${json.encode(snapshot.scoreboard?.toPromptJson())}\n'
      'Build the execution plan now.';
}
