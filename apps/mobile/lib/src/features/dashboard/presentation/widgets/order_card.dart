import 'package:flutter/material.dart';

import '../../../../core/formatting/formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/surface_card.dart';
import '../../domain/ranked_plan.dart';
import 'key_value_chip.dart';
import 'signal_badge.dart';

/// Expandable card for one ranked order.
///
/// Callers must key it by `order.key` so the expanded state belongs to the
/// asset, not to the list position.
class OrderCard extends StatelessWidget {
  const OrderCard({required this.rank, required this.order, super.key});

  /// 1-based position in the ranking.
  final int rank;
  final Order order;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final rec = order.recommendation;
    final ticker = order.ticker;
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 10),
      // The tile's ink must paint above the card's background, clipped to
      // its rounded corners.
      child: Material(
        type: MaterialType.transparency,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        child: Theme(
          data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 4,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
            iconColor: colors.dimmer,
            collapsedIconColor: colors.dimmer,
            title: Row(
              children: [
                SizedBox(
                  width: 22,
                  child: Text(
                    '$rank',
                    style: TextStyle(
                      color: colors.dimmer,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ),
                SignalBadge(isBuy: order.isBuy),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    ticker == null ? order.name : '${order.name}  $ticker',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: colors.text,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      Fmt.percent(rec.accuracy, decimals: 0, signed: false),
                      style: TextStyle(
                        color: colors.accent,
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      'accuracy',
                      style: TextStyle(color: colors.dimmer, fontSize: 9),
                    ),
                  ],
                ),
              ],
            ),
            children: [
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  KeyValueChip(
                    label: 'Exp. return (${rec.returnWindow})',
                    value: Fmt.percent(rec.expectedReturn),
                  ),
                  KeyValueChip(label: 'Sample', value: 'n=${rec.sampleSize}'),
                  KeyValueChip(
                    label: 'Conviction',
                    value: '${order.opportunity.score}/100',
                  ),
                  KeyValueChip(label: 'Leverage', value: 'X${order.leverage}'),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(Icons.flag_outlined, size: 15, color: colors.dim),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      rec.exitTrigger,
                      style: TextStyle(color: colors.dim, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
