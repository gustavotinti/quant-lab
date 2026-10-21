import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/horizon.dart';
import '../dashboard_providers.dart';

/// Short / Medium / Long switch (Material 3 SegmentedButton, styled by the
/// app theme).
class HorizonSelector extends ConsumerWidget {
  const HorizonSelector({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedHorizonProvider);
    return SegmentedButton<Horizon>(
      segments: [
        for (final h in Horizon.values)
          ButtonSegment(value: h, label: Text(h.label)),
      ],
      selected: {selected},
      onSelectionChanged: (selection) =>
          ref.read(selectedHorizonProvider.notifier).select(selection.single),
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
    );
  }
}
