/// Generates a natural-language execution plan from the dashboard's numbers.
///
/// The plan is guidance the user may follow by hand in their broker; the
/// app never places orders.
abstract interface class OracleRepository {
  /// Throws an `OracleFailure` when no plan could be produced.
  Future<String> executionPlan(String prompt);
}
