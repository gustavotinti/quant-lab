import 'portfolio.dart';

/// Could not load the portfolio for a reason other than missing access.
class PortfolioLoadFailure implements Exception {
  const PortfolioLoadFailure(this.cause);

  final Object cause;

  String get message => "Couldn't load the portfolio. Refresh to retry.";

  @override
  String toString() => 'PortfolioLoadFailure($cause)';
}

/// Read-only access to the broker portfolio. There is deliberately no
/// write or order method: QuantLab guides, it never executes trades.
abstract interface class PortfolioRepository {
  /// Returns null when the current account has no access to a portfolio.
  /// Throws [PortfolioLoadFailure] on any other problem.
  Future<Portfolio?> fetchPortfolio();
}
