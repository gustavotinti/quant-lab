/// Why the Oracle could not produce a plan. Always rendered as a friendly
/// message; raw exception text never reaches the user.
sealed class OracleFailure implements Exception {
  const OracleFailure();

  String get message;
}

/// The model endpoint answered with a non-200 status.
final class OracleHttpFailure extends OracleFailure {
  const OracleHttpFailure(this.statusCode, {this.detail});

  final int statusCode;

  /// Diagnostic text from the API, for logs only.
  final String? detail;

  @override
  String get message => switch (statusCode) {
    402 =>
      "The Oracle's AI quota for this project is used up. "
          'Try again later.',
    403 =>
      "This build isn't authorized to call the Oracle "
          '(API key restricted or disabled).',
    429 => 'The Oracle is busy right now. Try again in a minute.',
    >= 500 && < 600 =>
      'The AI service is having trouble right now. Try again shortly.',
    400 => "The Oracle couldn't process this request.",
    _ => 'The Oracle returned an unexpected error (HTTP $statusCode).',
  };

  @override
  String toString() => 'OracleHttpFailure($statusCode, $detail)';
}

/// The request never completed (offline, timeout...).
final class OracleNetworkFailure extends OracleFailure {
  const OracleNetworkFailure(this.cause);

  final Object cause;

  @override
  String get message => "Couldn't reach the Oracle. Check your connection.";

  @override
  String toString() => 'OracleNetworkFailure($cause)';
}

/// The model answered but produced no usable text.
final class OracleEmptyResponse extends OracleFailure {
  const OracleEmptyResponse();

  @override
  String get message => 'The Oracle returned an empty answer. Try again.';
}
