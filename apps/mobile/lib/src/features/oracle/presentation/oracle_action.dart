import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/theme/app_theme.dart';
import '../../dashboard/domain/dashboard_snapshot.dart';
import '../../dashboard/domain/ranked_plan.dart';
import '../../dashboard/presentation/dashboard_providers.dart';
import '../domain/oracle_prompt.dart';
import 'oracle_sheet.dart';

/// Entry point to the Oracle under the ranked orders.
///
/// Android with a key: the action button. Web: a short note instead (the
/// Oracle calls Gemini directly and only ships in the Android app).
/// Otherwise nothing.
class OracleAction extends ConsumerWidget {
  const OracleAction({required this.snapshot, required this.plan, super.key});

  final DashboardSnapshot snapshot;
  final RankedPlan plan;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    if (config.isWeb) {
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Text(
          'Oracle (AI execution plan) runs in the Android app.',
          textAlign: TextAlign.center,
          style: TextStyle(color: context.colors.dimmer, fontSize: 12),
        ),
      );
    }
    if (!config.oracleAvailable) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: OutlinedButton.icon(
        onPressed: () {
          final prompt = buildOraclePrompt(
            snapshot: snapshot,
            horizon: ref.read(selectedHorizonProvider),
            profile: ref.read(selectedRiskProfileProvider),
            plan: plan,
          );
          unawaited(showOracleSheet(context, prompt: prompt));
        },
        icon: const Icon(Icons.auto_awesome, size: 17),
        label: const Text('Oracle — execution plan'),
      ),
    );
  }
}
