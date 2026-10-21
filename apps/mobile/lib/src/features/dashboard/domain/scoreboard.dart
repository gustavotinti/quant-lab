import 'package:meta/meta.dart';

import '../../../core/json/json_object.dart';
import 'horizon.dart';

/// Realized track record of live-issued orders for one horizon.
@immutable
class HorizonScore {
  const HorizonScore({
    required this.closed,
    required this.open,
    this.hitRate,
    this.averageReturn,
  });

  factory HorizonScore.fromJson(JsonObject json) => HorizonScore(
    closed: json.integer('nFechados') ?? 0,
    open: json.integer('nAbertos') ?? 0,
    hitRate: json.number('hitRate'),
    averageReturn: json.number('retornoMedio'),
  );

  /// Signals whose window has completed.
  final int closed;

  /// Signals still running (marked to market).
  final int open;

  /// Share of closed signals that were right, as a ratio.
  final double? hitRate;
  final double? averageReturn;
}

/// The system scoreboard (`placar` in the JSON): the REAL hit rate of the
/// orders the lab issued, measured as each window completes.
@immutable
class Scoreboard {
  const Scoreboard({
    required this.totalSignals,
    required this.totalClosed,
    required this.byHorizon,
  });

  factory Scoreboard.fromJson(JsonObject json) {
    final perHorizon = json.object('porHorizonte');
    return Scoreboard(
      totalSignals: json.integer('totalSinais') ?? 0,
      totalClosed: json.integer('totalFechados') ?? 0,
      byHorizon: {
        for (final h in Horizon.values)
          if (perHorizon?.object(h.key) case final JsonObject score)
            h: HorizonScore.fromJson(score),
      },
    );
  }

  final int totalSignals;
  final int totalClosed;
  final Map<Horizon, HorizonScore> byHorizon;

  /// Compact representation sent to the Oracle as context.
  Map<String, Object?> toPromptJson() => {
    'totalSignals': totalSignals,
    'totalClosed': totalClosed,
    for (final MapEntry(key: h, value: s) in byHorizon.entries)
      h.name: {
        'closed': s.closed,
        'open': s.open,
        'hitRate': s.hitRate,
        'averageReturn': s.averageReturn,
      },
  };
}
