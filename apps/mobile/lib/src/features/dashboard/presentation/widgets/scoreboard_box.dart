import 'package:flutter/material.dart';

import '../../../../core/formatting/formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/info_box.dart';
import '../../domain/horizon.dart';
import '../../domain/scoreboard.dart';

/// The system scoreboard: the REAL hit rate of live-issued orders, measured
/// as each window completes (same data as the web dashboard).
class ScoreboardBox extends StatelessWidget {
  const ScoreboardBox({required this.scoreboard, super.key});

  final Scoreboard scoreboard;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    if (scoreboard.totalSignals == 0) {
      return const InfoBox(
        'Recommendation tracking has started — the real hit rate appears as '
        'each window completes.',
      );
    }
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: colors.panelFill,
        border: Border.all(color: colors.panelBorder),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final h in Horizon.values)
            if (scoreboard.byHorizon[h] case final HorizonScore score)
              ScoreboardRow(horizon: h, score: score),
          const SizedBox(height: 4),
          Text(
            '${scoreboard.totalClosed} of ${scoreboard.totalSignals} signals '
            'have completed their window. Closed = real results; open = '
            'marked to market.',
            style: TextStyle(fontSize: 11, color: colors.dimmer),
          ),
        ],
      ),
    );
  }
}

/// Hit rate for one horizon.
class ScoreboardRow extends StatelessWidget {
  const ScoreboardRow({required this.horizon, required this.score, super.key});

  final Horizon horizon;
  final HorizonScore score;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final hasClosed = score.closed > 0;
    final hitRate = score.hitRate;
    final hitColor = !hasClosed
        ? colors.dim
        : (hitRate ?? 0) >= 0.5
        ? colors.positive
        : colors.negative;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          SizedBox(
            width: 64,
            child: Text(
              horizon.label,
              style: TextStyle(fontSize: 12, color: colors.dim),
            ),
          ),
          Text(
            hasClosed
                ? Fmt.percent(hitRate, decimals: 0, signed: false)
                : Fmt.missing,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: hitColor,
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              hasClosed
                  ? 'real hit rate in ${score.closed} closed · '
                        '${score.open} open'
                  : '${score.open} open — measuring',
              style: TextStyle(fontSize: 11.5, color: colors.dimmer),
            ),
          ),
        ],
      ),
    );
  }
}
