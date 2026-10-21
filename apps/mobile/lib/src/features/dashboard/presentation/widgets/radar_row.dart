import 'package:flutter/material.dart';

import '../../../../core/formatting/formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/surface_card.dart';
import '../../domain/radar_signal.dart';

/// One Peak Radar reading with its reversal-probability meter.
class RadarRow extends StatelessWidget {
  const RadarRow({required this.signal, super.key});

  final RadarSignal signal;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final isTop = signal.kind == RadarKind.top;
    final tone = isTop ? colors.negative : colors.positive;
    return SurfaceCard(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      child: Row(
        children: [
          Semantics(
            label: isTop ? 'Top' : 'Bottom',
            excludeSemantics: true,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(color: tone.withValues(alpha: .4)),
                borderRadius: BorderRadius.circular(7),
              ),
              child: Text(
                isTop ? '▼ TOP' : '▲ BOTTOM',
                style: TextStyle(
                  color: tone,
                  fontWeight: FontWeight.w700,
                  fontSize: 11,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              signal.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w700, color: colors.text),
            ),
          ),
          const SizedBox(width: 8),
          ProbabilityBar(probability: signal.probability, isTop: isTop),
        ],
      ),
    );
  }
}

/// Horizontal meter filled to [probability], with the percentage on top.
class ProbabilityBar extends StatelessWidget {
  const ProbabilityBar({
    required this.probability,
    required this.isTop,
    super.key,
  });

  final double probability;
  final bool isTop;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final label = Fmt.percent(probability, decimals: 0, signed: false);
    return Semantics(
      label: '$label reversal probability',
      excludeSemantics: true,
      child: SizedBox(
        width: 96,
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            Container(
              height: 12,
              decoration: BoxDecoration(
                color: colors.trackFill,
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            FractionallySizedBox(
              widthFactor: probability.isFinite
                  ? probability.clamp(0, 1).toDouble()
                  : 0,
              child: Container(
                height: 12,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isTop
                        ? [colors.negativeTrack, colors.negative]
                        : [colors.positiveTrack, colors.positive],
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            Positioned(
              right: 8,
              child: Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 12,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
