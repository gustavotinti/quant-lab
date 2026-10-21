import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// BUY / SELL pill. Named to avoid clashing with Material's `Badge`.
class SignalBadge extends StatelessWidget {
  const SignalBadge({required this.isBuy, super.key});

  final bool isBuy;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      label: isBuy ? 'Buy signal' : 'Sell signal',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: isBuy
                ? [colors.positive, colors.positiveDeep]
                : [colors.negative, colors.negativeDeep],
          ),
          borderRadius: BorderRadius.circular(7),
        ),
        child: Text(
          isBuy ? '▲ BUY' : '▼ SELL',
          style: TextStyle(
            color: isBuy ? colors.onPositive : colors.onNegative,
            fontWeight: FontWeight.w800,
            fontSize: 11,
          ),
        ),
      ),
    );
  }
}
