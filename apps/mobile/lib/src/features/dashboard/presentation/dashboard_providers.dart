import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/http_client_provider.dart';
import '../data/http_dashboard_repository.dart';
import '../domain/dashboard_repository.dart';
import '../domain/dashboard_snapshot.dart';
import '../domain/horizon.dart';
import '../domain/ranked_plan.dart';
import '../domain/risk_profile.dart';

final dashboardRepositoryProvider = Provider<DashboardRepository>(
  (ref) => HttpDashboardRepository(
    client: ref.watch(httpClientProvider),
    uri: ref.watch(appConfigProvider).dashboardUri,
  ),
);

/// Failures are shown with an explicit Retry instead of Riverpod's silent
/// exponential-backoff retries.
Duration? _noAutomaticRetry(int retryCount, Object error) => null;

/// Loads the dashboard; `AsyncValue` models loading / error / data.
final dashboardControllerProvider =
    AsyncNotifierProvider<DashboardController, DashboardSnapshot>(
      DashboardController.new,
      retry: _noAutomaticRetry,
    );

class DashboardController extends AsyncNotifier<DashboardSnapshot> {
  @override
  Future<DashboardSnapshot> build() =>
      ref.watch(dashboardRepositoryProvider).fetchDashboard();

  /// Reloads the snapshot while keeping the current one on screen.
  ///
  /// Never throws: a failed refresh leaves the state as an `AsyncError`
  /// that still carries the previous value, which the page reports with a
  /// SnackBar.
  Future<void> refresh() async {
    ref.invalidateSelf();
    try {
      await future;
    } on Object {
      // Surfaced through `state`.
    }
  }
}

final selectedHorizonProvider = NotifierProvider<SelectedHorizon, Horizon>(
  SelectedHorizon.new,
);

class SelectedHorizon extends Notifier<Horizon> {
  @override
  Horizon build() => Horizon.short;

  void select(Horizon horizon) => state = horizon;
}

final selectedRiskProfileProvider =
    NotifierProvider<SelectedRiskProfile, RiskProfile>(SelectedRiskProfile.new);

class SelectedRiskProfile extends Notifier<RiskProfile> {
  @override
  RiskProfile build() => RiskProfile.moderate;

  void select(RiskProfile profile) => state = profile;
}

/// The orders for the selected horizon and profile, or null until the
/// dashboard has loaded. Derived state: recomputed only when an input
/// changes, never inside `build`.
final rankedPlanProvider = Provider<RankedPlan?>((ref) {
  final snapshot = ref.watch(dashboardControllerProvider).value;
  if (snapshot == null) return null;
  return rankOrders(
    snapshot,
    ref.watch(selectedHorizonProvider),
    ref.watch(selectedRiskProfileProvider),
  );
});
