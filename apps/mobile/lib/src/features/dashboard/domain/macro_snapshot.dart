import 'package:meta/meta.dart';

import '../../../core/json/json_object.dart';

/// Direction of a macro series over its recent window.
enum Trend {
  rising,
  falling,
  stable,
  unknown;

  static Trend fromWire(String? value) => switch (value) {
    'subindo' => rising,
    'caindo' => falling,
    'estavel' => stable,
    _ => unknown,
  };
}

/// The macro backdrop shown in the strip at the top of the dashboard.
@immutable
class MacroSnapshot {
  const MacroSnapshot({
    this.selic,
    this.selicTrend = Trend.unknown,
    this.cpi12m,
    this.inflationTrend = Trend.unknown,
    this.realRate,
    this.usdBrl,
    this.us10y,
    this.us10yTrend = Trend.unknown,
    this.strongUsd,
  });

  factory MacroSnapshot.fromJson(JsonObject json) => MacroSnapshot(
    selic: json.number('selic'),
    selicTrend: Trend.fromWire(json.string('selicDirecao')),
    cpi12m: json.number('ipca12m'),
    inflationTrend: Trend.fromWire(json.string('inflacaoTendencia')),
    realRate: json.number('juroReal'),
    usdBrl: json.number('dolar'),
    us10y: json.number('us10y'),
    us10yTrend: Trend.fromWire(json.string('us10yDirecao')),
    strongUsd: json.boolean('dxyForte'),
  );

  /// Brazil's policy rate, in percent (e.g. `14.25`).
  final double? selic;
  final Trend selicTrend;

  /// Brazilian CPI (IPCA) over 12 months, as a ratio.
  final double? cpi12m;
  final Trend inflationTrend;

  /// Ex-ante real rate per year, as a ratio.
  final double? realRate;
  final double? usdBrl;

  /// US 10-year Treasury yield, in percent.
  final double? us10y;
  final Trend us10yTrend;

  /// Whether the dollar index is in a strong regime.
  final bool? strongUsd;

  /// Compact representation sent to the Oracle as context.
  Map<String, Object?> toPromptJson() => {
    'selicPct': selic,
    'selicTrend': selicTrend.name,
    'cpi12m': cpi12m,
    'inflationTrend': inflationTrend.name,
    'realRate': realRate,
    'usdBrl': usdBrl,
    'us10yPct': us10y,
    'us10yTrend': us10yTrend.name,
    'strongUsd': strongUsd,
  };
}
