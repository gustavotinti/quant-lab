import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../domain/dashboard_failure.dart';
import '../domain/dashboard_snapshot.dart';
import 'dashboard_providers.dart';
import 'refresh_all.dart';
import 'widgets/dashboard_content.dart';
import 'widgets/dashboard_status_views.dart';

/// Home screen: loading, error (with Retry) or the dashboard.
///
/// A failed refresh keeps the last snapshot on screen and reports the
/// failure with a SnackBar instead of hiding it.
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen<AsyncValue<DashboardSnapshot>>(dashboardControllerProvider, (
      previous,
      next,
    ) {
      final refreshFailed =
          next is AsyncError<DashboardSnapshot> &&
          next.hasValue &&
          (previous?.isLoading ?? false);
      if (!refreshFailed) return;
      final error = next.error;
      final reason = error is DashboardFailure ? ' ${error.message}' : '';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text("Couldn't refresh — showing the last data.$reason"),
            action: SnackBarAction(
              label: 'Retry',
              onPressed: () => refreshAll(ref),
            ),
          ),
        );
    });

    final state = ref.watch(dashboardControllerProvider);
    final colors = context.colors;
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: colors.accent,
          backgroundColor: colors.card,
          onRefresh: () => refreshAll(ref),
          child: switch (state) {
            AsyncValue(:final value?) => DashboardContent(snapshot: value),
            AsyncValue(isLoading: true) => const DashboardLoadingView(),
            AsyncValue(:final error?) => DashboardErrorView(
              error: error,
              onRetry: () => refreshAll(ref),
            ),
            _ => const DashboardLoadingView(),
          },
        ),
      ),
    );
  }
}
