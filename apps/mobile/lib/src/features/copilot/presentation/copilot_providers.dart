import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/asset_portfolio_repository.dart';
import '../domain/portfolio.dart';
import '../domain/portfolio_repository.dart';

/// The owner's live portfolio. Defaults to "no access"; the Android
/// bootstrap overrides it with the Firestore implementation.
final portfolioRepositoryProvider = Provider<PortfolioRepository>(
  (ref) => const _NoAccessPortfolioRepository(),
);

/// Bundled illustrative portfolio for the web demo.
final samplePortfolioRepositoryProvider = Provider<PortfolioRepository>(
  (ref) => AssetPortfolioRepository(bundle: rootBundle),
);

/// The live portfolio of the signed-in account, keyed by its uid.
///
/// Keyed so one account can never be shown another's cached positions: a
/// different uid is a different provider instance that starts empty.
/// Auto-disposed so the owner's private data leaves memory as soon as the
/// Copilot stops showing it (e.g. on sign-out).
final livePortfolioProvider = FutureProvider.autoDispose
    .family<Portfolio?, String>(
      (ref, uid) => ref.watch(portfolioRepositoryProvider).fetchPortfolio(),
      retry: (_, _) => null,
    );

final samplePortfolioProvider = FutureProvider<Portfolio?>(
  (ref) => ref.watch(samplePortfolioRepositoryProvider).fetchPortfolio(),
  retry: (_, _) => null,
);

class _NoAccessPortfolioRepository implements PortfolioRepository {
  const _NoAccessPortfolioRepository();

  @override
  Future<Portfolio?> fetchPortfolio() async => null;
}
