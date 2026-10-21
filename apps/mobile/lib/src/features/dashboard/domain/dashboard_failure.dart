/// Why the dashboard could not be loaded. Rendered as the error state.
sealed class DashboardFailure implements Exception {
  const DashboardFailure();

  /// Short, user-facing explanation.
  String get message;
}

/// The request never completed (offline, DNS, timeout, CORS...).
final class DashboardNetworkFailure extends DashboardFailure {
  const DashboardNetworkFailure(this.cause);

  final Object cause;

  @override
  String get message => "Couldn't reach the server. Check your connection.";

  @override
  String toString() => 'DashboardNetworkFailure($cause)';
}

/// The server answered with a non-200 status.
final class DashboardHttpFailure extends DashboardFailure {
  const DashboardHttpFailure(this.statusCode);

  final int statusCode;

  @override
  String get message => 'The server answered with HTTP $statusCode.';

  @override
  String toString() => 'DashboardHttpFailure($statusCode)';
}

/// The payload was not valid JSON or did not match the contract.
final class DashboardFormatFailure extends DashboardFailure {
  const DashboardFormatFailure(this.detail);

  final String detail;

  @override
  String get message => 'The dashboard data arrived in an unexpected format.';

  @override
  String toString() => 'DashboardFormatFailure($detail)';
}
