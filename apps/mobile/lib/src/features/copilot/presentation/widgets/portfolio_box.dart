import 'package:flutter/material.dart';

import '../../../../core/formatting/formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../../domain/portfolio.dart';

/// Read-only list of broker positions with leveraged P&L.
class PortfolioBox extends StatelessWidget {
  const PortfolioBox({required this.portfolio, super.key, this.action});

  final Portfolio portfolio;

  /// Optional trailing action in the footer (e.g. sign out).
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final action = this.action;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        border: Border.all(color: colors.panelBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (portfolio.isSample) ...[
            const SampleDataLabel(),
            const SizedBox(height: 8),
          ],
          if (portfolio.positions.isEmpty)
            Text(
              'No open positions on eToro.',
              style: TextStyle(fontSize: 12.5, color: colors.dim),
            )
          else
            for (final p in portfolio.positions) PositionRow(position: p),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Text(
                  'P&L with leverage · pipeline quotes (~2h)',
                  style: TextStyle(fontSize: 10.5, color: colors.dimmer),
                ),
              ),
              ?action,
            ],
          ),
        ],
      ),
    );
  }
}

/// One position: direction, name, leverage and leveraged P&L.
class PositionRow extends StatelessWidget {
  const PositionRow({required this.position, super.key});

  final Position position;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final pnl = position.leveragedPnl;
    final pnlColor = pnl == null
        ? colors.dim
        : pnl >= 0
        ? colors.positive
        : colors.negative;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Semantics(
            label: position.isBuy ? 'Long' : 'Short',
            excludeSemantics: true,
            child: Text(
              position.isBuy ? '▲' : '▼',
              style: TextStyle(
                fontSize: 13,
                color: position.isBuy ? colors.positive : colors.negative,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '${position.name} · X${position.leverage}',
              style: const TextStyle(fontSize: 13),
            ),
          ),
          Text(
            Fmt.percent(pnl),
            style: TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w800,
              color: pnlColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// Marks illustrative content so it is never mistaken for a real account.
class SampleDataLabel extends StatelessWidget {
  const SampleDataLabel({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            border: Border.all(color: colors.warning.withValues(alpha: .5)),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            'Sample data',
            style: TextStyle(
              color: colors.warning,
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'illustrative positions only',
            style: TextStyle(color: colors.dimmer, fontSize: 11),
          ),
        ),
      ],
    );
  }
}
