import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../domain/dashboard_failure.dart';

/// First-load spinner. A scrollable so pull-to-refresh keeps working.
class DashboardLoadingView extends StatelessWidget {
  const DashboardLoadingView({super.key});

  @override
  Widget build(BuildContext context) => ListView(
    physics: const AlwaysScrollableScrollPhysics(),
    children: const [
      SizedBox(height: 120),
      Center(child: CircularProgressIndicator()),
    ],
  );
}

/// First-load failure with an explicit Retry (pull-to-refresh also works).
class DashboardErrorView extends StatelessWidget {
  const DashboardErrorView({
    required this.error,
    required this.onRetry,
    super.key,
  });

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final error = this.error;
    final detail = error is DashboardFailure
        ? error.message
        : 'Something went wrong while loading.';
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(28),
      children: [
        const SizedBox(height: 92),
        Icon(Icons.cloud_off, color: colors.dimmer, size: 42),
        const SizedBox(height: 12),
        Text(
          "Couldn't load the dashboard.",
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.text, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        Text(
          detail,
          textAlign: TextAlign.center,
          style: TextStyle(color: colors.dim),
        ),
        const SizedBox(height: 18),
        Center(
          child: FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh, size: 18),
            label: const Text('Retry'),
          ),
        ),
      ],
    );
  }
}
