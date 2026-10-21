import 'package:flutter/material.dart';

import '../../../../core/formatting/formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/surface_card.dart';
import '../../domain/macro_snapshot.dart';

/// Two-column grid of macro indicators.
class MacroStrip extends StatelessWidget {
  const MacroStrip({required this.macro, super.key});

  final MacroSnapshot macro;

  static const _spacing = 10.0;

  @override
  Widget build(BuildContext context) {
    final m = macro;
    final tiles = [
      MacroTile(
        label: 'Selic',
        value: '${Fmt.number(m.selic)}%',
        trend: m.selicTrend,
      ),
      MacroTile(
        label: 'CPI (BR) 12m',
        value: Fmt.percent(m.cpi12m, signed: false),
        trend: m.inflationTrend,
      ),
      MacroTile(
        label: 'Real rate',
        value: '${Fmt.percent(m.realRate, signed: false)}/yr',
      ),
      MacroTile(label: 'USD/BRL', value: Fmt.number(m.usdBrl)),
      MacroTile(
        label: '10y Treasury',
        value: '${Fmt.number(m.us10y)}%',
        trend: m.us10yTrend,
      ),
      MacroTile(
        label: 'Global USD',
        value: switch (m.strongUsd) {
          true => 'strong',
          false => 'weak',
          null => Fmt.missing,
        },
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final tileWidth = (constraints.maxWidth - _spacing) / 2;
        return Wrap(
          spacing: _spacing,
          runSpacing: _spacing,
          children: [
            for (final tile in tiles) SizedBox(width: tileWidth, child: tile),
          ],
        );
      },
    );
  }
}

/// One macro indicator with an optional trend line.
class MacroTile extends StatelessWidget {
  const MacroTile({
    required this.label,
    required this.value,
    super.key,
    this.trend = Trend.unknown,
  });

  final String label;
  final String value;
  final Trend trend;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (glyph, color) = switch (trend) {
      Trend.rising => ('▲', colors.positive),
      Trend.falling => ('▼', colors.negative),
      Trend.stable => ('◆', colors.warning),
      Trend.unknown => ('', colors.dim),
    };
    return SurfaceCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              color: colors.dimmer,
              fontSize: 10,
              letterSpacing: .8,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: colors.text,
            ),
          ),
          if (trend != Trend.unknown)
            Semantics(
              label: trend.name,
              excludeSemantics: true,
              child: Text(
                '$glyph ${trend.name}',
                style: TextStyle(fontSize: 11, color: color),
              ),
            ),
        ],
      ),
    );
  }
}
