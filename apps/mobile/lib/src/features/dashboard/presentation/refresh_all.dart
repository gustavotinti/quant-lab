import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../copilot/presentation/copilot_providers.dart';
import 'dashboard_providers.dart';

/// The one refresh action of the home screen, shared by the header button,
/// pull-to-refresh and every Retry: reloads the dashboard and re-fetches the
/// live portfolio (which also retries a failed portfolio load).
///
/// Never throws; failures surface through the providers' state.
Future<void> refreshAll(WidgetRef ref) async {
  ref.invalidate(livePortfolioProvider);
  await ref.read(dashboardControllerProvider.notifier).refresh();
}
