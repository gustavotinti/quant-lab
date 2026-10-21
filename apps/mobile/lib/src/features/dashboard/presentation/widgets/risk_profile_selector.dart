import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/risk_profile.dart';
import '../dashboard_providers.dart';

/// Conservative / Moderate / Aggressive chips.
class RiskProfileSelector extends ConsumerWidget {
  const RiskProfileSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedRiskProfileProvider);
    final colors = context.colors;
    return Wrap(
      spacing: 8,
      runSpacing: 4,
      children: [
        for (final p in RiskProfile.values)
          ChoiceChip(
            label: Text(p.label),
            selected: p == selected,
            labelStyle: p == selected ? TextStyle(color: colors.text) : null,
            onSelected: (_) =>
                ref.read(selectedRiskProfileProvider.notifier).select(p),
          ),
      ],
    );
  }
}
