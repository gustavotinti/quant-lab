import 'package:meta/meta.dart';

import '../../../core/json/json_object.dart';
import 'horizon.dart';
import 'macro_snapshot.dart';
import 'model_portfolio.dart';
import 'opportunity.dart';
import 'radar_signal.dart';
import 'risk_profile.dart';
import 'scoreboard.dart';

/// Everything the pipeline published for one horizon.
@immutable
class HorizonData {
  const HorizonData({
    required this.label,
    required this.opportunities,
    required this.portfolios,
    this.window,
  });

  factory HorizonData.fromJson(JsonObject json, Horizon horizon) {
    final portfolios = json.object('carteiras');
    return HorizonData(
      label: json.string('label') ?? horizon.label,
      window: json.string('janela'),
      opportunities: [
        for (final o in json.objects('oportunidades')) Opportunity.fromJson(o),
      ],
      portfolios: {
        for (final p in RiskProfile.values)
          // The app shows the eToro-tradable variant of each portfolio.
          if (portfolios?.object(p.key)?.object('etoro')
              case final JsonObject etoro)
            p: ModelPortfolio.fromJson(etoro),
      },
    );
  }

  /// Human label, e.g. `Short term`.
  final String label;

  /// Holding window, e.g. `up to ~3 months`.
  final String? window;
  final List<Opportunity> opportunities;
  final Map<RiskProfile, ModelPortfolio> portfolios;
}

/// Typed view of `dashboard.json`, produced by `lab publish`
/// (apps/lab_cli/lib/src/publish.dart).
@immutable
class DashboardSnapshot {
  const DashboardSnapshot({
    required this.horizons,
    this.radar = const [],
    this.generatedAt,
    this.lastObservation,
    this.macro,
    this.scoreboard,
  });

  /// Parses the decoded JSON document.
  ///
  /// Throws [JsonContractException] when the document does not match the
  /// contract (wrong types, missing ids). Optional sections may be absent.
  factory DashboardSnapshot.fromJson(Object? decoded) {
    final json = JsonObject.from(decoded);
    final horizons = json.object('horizontes');
    return DashboardSnapshot(
      generatedAt: json.dateTime('geradoEm'),
      lastObservation: json.dateTime('ultimaObservacao'),
      macro: switch (json.object('macro')) {
        final JsonObject m => MacroSnapshot.fromJson(m),
        null => null,
      },
      horizons: {
        for (final h in Horizon.values)
          if (horizons?.object(h.key) case final JsonObject data)
            h: HorizonData.fromJson(data, h),
      },
      radar: [
        for (final r in json.objects('radarPicos')) RadarSignal.fromJson(r),
      ],
      scoreboard: switch (json.object('placar')) {
        final JsonObject s => Scoreboard.fromJson(s),
        null => null,
      },
    );
  }

  /// When the pipeline generated this snapshot.
  final DateTime? generatedAt;

  /// Date of the most recent market observation behind the numbers.
  final DateTime? lastObservation;
  final MacroSnapshot? macro;
  final Map<Horizon, HorizonData> horizons;
  final List<RadarSignal> radar;
  final Scoreboard? scoreboard;

  String horizonLabel(Horizon horizon) =>
      horizons[horizon]?.label ?? horizon.label;
}
