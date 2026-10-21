import 'package:meta/meta.dart';

import '../../../core/json/json_object.dart';

/// Which extreme the Peak Radar thinks the asset is stretched to.
enum RadarKind { top, bottom }

/// A Peak Radar reading: the empirical probability of a reversal within
/// ~1 month, calibrated on analogous historical episodes.
@immutable
class RadarSignal {
  const RadarSignal({
    required this.id,
    required this.name,
    required this.kind,
    required this.probability,
    required this.sampleSize,
    this.ticker,
    this.medianForwardReturn,
  });

  factory RadarSignal.fromJson(JsonObject json) => RadarSignal(
    id: json.requireString('id'),
    name: json.string('nome') ?? '—',
    kind: json.string('tipo') == 'topo' ? RadarKind.top : RadarKind.bottom,
    probability: json.number('prob') ?? 0,
    sampleSize: json.integer('n') ?? 0,
    ticker: json.string('ticker'),
    medianForwardReturn: json.number('medianaFwd21'),
  );

  final String id;
  final String name;
  final RadarKind kind;

  /// Probability of a reversal, as a ratio (not clamped).
  final double probability;

  /// Number of analogous episodes behind [probability].
  final int sampleSize;
  final String? ticker;

  /// Median 21-session forward return across the analogues.
  final double? medianForwardReturn;
}
