import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/formatting/formatters.dart';
import '../../../../core/theme/app_theme.dart';
import '../dashboard_providers.dart';
import '../refresh_all.dart';

/// Brand line, data date and a refresh button (pull-to-refresh does not
/// drag with a mouse on Flutter Web).
class DashboardHeader extends ConsumerWidget {
  const DashboardHeader({required this.lastObservation, super.key});

  final DateTime? lastObservation;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final isRefreshing = ref.watch(
      dashboardControllerProvider.select((s) => s.isLoading),
    );
    final date = Fmt.date(lastObservation);
    return Row(
      children: [
        Expanded(
          child: Semantics(
            header: true,
            child: Text.rich(
              TextSpan(
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -.5,
                ),
                children: [
                  TextSpan(
                    text: 'Quant',
                    style: TextStyle(color: colors.text),
                  ),
                  TextSpan(
                    text: 'Lab',
                    style: TextStyle(color: colors.accent),
                  ),
                  if (date.isNotEmpty)
                    TextSpan(
                      text: '   data through $date',
                      style: TextStyle(
                        color: colors.dimmer,
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          tooltip: 'Refresh',
          color: colors.dim,
          onPressed: isRefreshing ? null : () => refreshAll(ref),
          icon: isRefreshing
              ? SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: colors.dim,
                  ),
                )
              : const Icon(Icons.refresh),
        ),
      ],
    );
  }
}
