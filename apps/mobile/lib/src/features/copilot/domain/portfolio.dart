import 'package:meta/meta.dart';

import '../../../core/json/json_object.dart';

/// An open broker position, read-only (synced by the pipeline).
@immutable
class Position {
  const Position({
    required this.name,
    required this.isBuy,
    required this.leverage,
    this.openRate,
    this.currentRate,
  });

  factory Position.fromJson(JsonObject json) => Position(
    name: json.string('nome') ?? '—',
    isBuy: json.boolean('isBuy') ?? false,
    leverage: json.integer('leverage') ?? 1,
    openRate: json.number('openRate'),
    currentRate: json.number('currentRate'),
  );

  final String name;

  /// Long when true, short when false.
  final bool isBuy;
  final int leverage;
  final double? openRate;
  final double? currentRate;

  /// Leveraged profit and loss as a ratio of the margin, or null when the
  /// quotes are missing: `(current / open - 1) * leverage` for a long and
  /// `(1 - current / open) * leverage` for a short.
  double? get leveragedPnl {
    final open = openRate;
    final current = currentRate;
    if (open == null || current == null || open == 0) return null;
    final move = isBuy ? current / open - 1 : 1 - current / open;
    return move * leverage;
  }
}

/// A snapshot of the broker account (`private/portfolio` in Firestore, or
/// the bundled sample on web).
@immutable
class Portfolio {
  const Portfolio({
    required this.positions,
    this.updatedAt,
    this.isSample = false,
  });

  factory Portfolio.fromJson(Object? decoded) {
    final json = JsonObject.from(decoded);
    return Portfolio(
      updatedAt: json.dateTime('atualizadoEm'),
      isSample: json.boolean('sample') ?? false,
      positions: [
        for (final p in json.objects('posicoes')) Position.fromJson(p),
      ],
    );
  }

  final List<Position> positions;
  final DateTime? updatedAt;

  /// Illustrative data, not a real account.
  final bool isSample;
}
