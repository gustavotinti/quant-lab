import 'dashboard_snapshot.dart';

/// Source of the published dashboard.
abstract interface class DashboardRepository {
  /// Fetches and parses the latest snapshot.
  ///
  /// Throws a `DashboardFailure` on any network, HTTP or format problem.
  Future<DashboardSnapshot> fetchDashboard();
}
