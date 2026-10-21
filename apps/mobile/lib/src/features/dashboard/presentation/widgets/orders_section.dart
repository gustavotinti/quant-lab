import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/info_box.dart';
import '../../../../core/widgets/section_title.dart';
import '../../../oracle/presentation/oracle_action.dart';
import '../../domain/dashboard_snapshot.dart';
import '../dashboard_providers.dart';
import 'cash_box.dart';
import 'order_card.dart';

/// "What to do now": the ranked orders for the selected horizon/profile,
/// the cash share and the Oracle entry point.
class OrdersSection extends ConsumerWidget {
  const OrdersSection({required this.snapshot, super.key});

  final DashboardSnapshot snapshot;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final horizon = ref.watch(selectedHorizonProvider);
    final profile = ref.watch(selectedRiskProfileProvider);
    final plan = ref.watch(rankedPlanProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          'What to do now',
          subtitle:
              '${snapshot.horizonLabel(horizon).toLowerCase()} · '
              '${profile.label.toLowerCase()}',
        ),
        const SizedBox(height: 8),
        if (plan == null || plan.orders.isEmpty)
          const InfoBox(
            'No order clears this profile accuracy cutoff on this horizon — '
            'the lab would rather stay out than guess.',
          )
        else ...[
          for (final (i, order) in plan.orders.indexed)
            OrderCard(key: ValueKey(order.key), rank: i + 1, order: order),
          CashBox(cashPct: plan.cashPct, realRate: snapshot.macro?.realRate),
          OracleAction(snapshot: snapshot, plan: plan),
        ],
      ],
    );
  }
}
