import 'package:flutter/material.dart';

import '../../../../core/widgets/info_box.dart';
import '../../../../core/widgets/section_title.dart';
import '../../domain/radar_signal.dart';
import 'radar_row.dart';

/// Peak Radar: assets in a stretched state, most probable reversals first.
class RadarSection extends StatelessWidget {
  const RadarSection({required this.signals, super.key});

  final List<RadarSignal> signals;

  static const maxRows = 12;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const SectionTitle(
        'Peak Radar',
        subtitle:
            'probability of a reversal in ~1 month, calibrated on identical '
            'episodes',
      ),
      const SizedBox(height: 8),
      if (signals.isEmpty)
        const InfoBox('No asset in a stretched state today.')
      else
        for (final s in signals.take(maxRows))
          RadarRow(key: ValueKey('radar-${s.id}'), signal: s),
    ],
  );
}
