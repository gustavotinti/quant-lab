import 'package:flutter/material.dart';

import '../../../../core/formatting/formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/surface_card.dart';

/// The share the plan keeps in cash / fixed income.
class CashBox extends StatelessWidget {
  const CashBox({required this.cashPct, super.key, this.realRate});

  final double cashPct;

  /// Real interest rate per year, as a ratio.
  final double? realRate;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    margin: const EdgeInsets.only(top: 2),
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    child: Text(
      'Cash/fixed income: ${Fmt.percent(cashPct, decimals: 0, signed: false)}'
      ' — with a ${Fmt.percent(realRate, signed: false)}/yr real rate, cash '
      'is a position too.',
      style: TextStyle(color: context.colors.dim, fontSize: 13),
    ),
  );
}
