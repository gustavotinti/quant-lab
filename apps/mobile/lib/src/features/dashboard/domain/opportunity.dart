import 'package:meta/meta.dart';

import '../../../core/json/json_object.dart';

/// What the pipeline recommends for an asset. The app displays it; it never
/// places orders.
enum TradeAction {
  buy,
  sell,
  stayOut;

  static TradeAction fromWire(String? value) => switch (value) {
    'comprar' => buy,
    'vender' => sell,
    _ => stayOut,
  };
}

/// The actionable part of an opportunity (`recomendacao` in the JSON).
@immutable
class Recommendation {
  const Recommendation({
    required this.action,
    required this.accuracy,
    required this.sampleSize,
    required this.returnWindow,
    required this.exitTrigger,
    this.expectedReturn,
    this.origin,
  });

  factory Recommendation.fromJson(JsonObject json) => Recommendation(
    action: TradeAction.fromWire(json.string('acao')),
    accuracy: json.number('assertividade') ?? 0,
    sampleSize: json.integer('base') ?? 0,
    returnWindow: json.string('janelaRetorno') ?? '',
    exitTrigger: json.string('gatilho') ?? '',
    expectedReturn: json.number('retornoEsperado'),
    origin: json.string('origem'),
  );

  final TradeAction action;

  /// Historical out-of-sample hit rate of the strategy, as a ratio.
  final double accuracy;

  /// Number of historical trades behind [accuracy].
  final int sampleSize;

  /// Window the expected return refers to, e.g. `3m`.
  final String returnWindow;

  /// Exit rule (target / invalidation), as published by the pipeline.
  final String exitTrigger;

  /// Expected return over [returnWindow], as a ratio.
  final double? expectedReturn;

  /// `radar` when the order was issued by the Peak Radar.
  final String? origin;
}

/// An asset scored for one horizon (`oportunidades[]` in the JSON).
@immutable
class Opportunity {
  const Opportunity({
    required this.id,
    required this.name,
    required this.score,
    this.ticker,
    this.recommendation,
  });

  factory Opportunity.fromJson(JsonObject json) => Opportunity(
    id: json.requireString('id'),
    name: json.string('nome') ?? '—',
    score: json.integer('score') ?? 0,
    ticker: json.object('etoro')?.string('ticker'),
    recommendation: switch (json.object('recomendacao')) {
      final JsonObject r => Recommendation.fromJson(r),
      null => null,
    },
  );

  final String id;
  final String name;

  /// Conviction score, 0-100.
  final int score;

  /// eToro ticker, when the asset is tradable there.
  final String? ticker;
  final Recommendation? recommendation;
}
