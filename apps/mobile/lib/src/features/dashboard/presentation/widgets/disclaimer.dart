import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';

/// Mandatory disclaimer shown under every set of opportunities.
class Disclaimer extends StatelessWidget {
  const Disclaimer({super.key});

  static const text =
      'Statistics derived from public data (central banks, exchanges). '
      'Not investment advice. Historical accuracy does not guarantee future '
      'results. Leverage can produce losses exceeding invested capital.';

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
      decoration: BoxDecoration(
        border: Border(left: BorderSide(color: colors.warning, width: 3)),
      ),
      child: Text(text, style: TextStyle(color: colors.dim, fontSize: 12)),
    );
  }
}
