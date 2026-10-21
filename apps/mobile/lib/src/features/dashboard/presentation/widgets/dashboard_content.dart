import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/widgets/section_title.dart';
import '../../../copilot/presentation/copilot_section.dart';
import '../../domain/dashboard_snapshot.dart';
import 'dashboard_header.dart';
import 'disclaimer.dart';
import 'horizon_selector.dart';
import 'macro_strip.dart';
import 'orders_section.dart';
import 'radar_section.dart';
import 'risk_profile_selector.dart';
import 'scoreboard_box.dart';

/// The loaded dashboard. Each section is its own widget watching only the
/// providers it needs, so a chip tap rebuilds the orders, not the page.
class DashboardContent extends StatelessWidget {
  const DashboardContent({required this.snapshot, super.key});

  final DashboardSnapshot snapshot;

  /// Content column width on tablets, desktop and the web.
  static const maxContentWidth = 560.0;

  @override
  Widget build(BuildContext context) {
    final macro = snapshot.macro;
    final scoreboard = snapshot.scoreboard;
    return LayoutBuilder(
      builder: (context, constraints) {
        // Center a fixed-width column but keep the whole viewport
        // scrollable (wheel and drag work outside the column too).
        final gutter = math.max(
          16.0,
          (constraints.maxWidth - maxContentWidth) / 2,
        );
        return ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.fromLTRB(gutter, 8, gutter, 40),
          children: [
            DashboardHeader(lastObservation: snapshot.lastObservation),
            const SizedBox(height: 16),
            const HorizonSelector(),
            const SizedBox(height: 10),
            const RiskProfileSelector(),
            const SizedBox(height: 20),
            if (macro != null) MacroStrip(macro: macro),
            const SizedBox(height: 24),
            OrdersSection(snapshot: snapshot),
            const SizedBox(height: 24),
            RadarSection(signals: snapshot.radar),
            const SizedBox(height: 24),
            const CopilotSection(),
            const SizedBox(height: 24),
            const SectionTitle(
              'System scoreboard',
              subtitle: 'REAL hit rate of live-issued orders — no hindsight',
            ),
            const SizedBox(height: 8),
            if (scoreboard != null) ScoreboardBox(scoreboard: scoreboard),
            const SizedBox(height: 20),
            const Disclaimer(),
          ],
        );
      },
    );
  }
}
