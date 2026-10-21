import 'package:meta/meta.dart';

import '../../../core/json/json_object.dart';

/// One sized position of a model portfolio.
@immutable
class Allocation {
  const Allocation({
    required this.opportunityId,
    required this.weight,
    required this.leverage,
  });

  factory Allocation.fromJson(JsonObject json) => Allocation(
    opportunityId: json.requireString('id'),
    weight: json.number('peso') ?? 0,
    leverage: json.integer('alavancagem') ?? 1,
  );

  final String opportunityId;

  /// Share of capital, as a ratio.
  final double weight;
  final int leverage;
}

/// The portfolio the pipeline sized for one horizon and risk profile
/// (`carteiras.{profile}.etoro` in the JSON).
@immutable
class ModelPortfolio {
  const ModelPortfolio({required this.allocations, required this.cashPct});

  factory ModelPortfolio.fromJson(JsonObject json) => ModelPortfolio(
    allocations: [
      for (final o in json.objects('ordens')) Allocation.fromJson(o),
    ],
    cashPct: json.number('caixaPct') ?? 1,
  );

  final List<Allocation> allocations;

  /// Share kept in cash / fixed income, as published (not clamped).
  final double cashPct;
}
