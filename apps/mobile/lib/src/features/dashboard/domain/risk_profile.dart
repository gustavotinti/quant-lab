/// Risk profile. Only a label and a key: the sizing policy (accuracy cutoffs,
/// leverage caps, risk per trade) lives in the pipeline's domain
/// (`PortfolioSizer`) and arrives ready-made in `dashboard.json`.
enum RiskProfile {
  conservative('conservador', 'Conservative'),
  moderate('moderado', 'Moderate'),
  aggressive('agressivo', 'Aggressive');

  const RiskProfile(this.key, this.label);

  /// Wire name in `dashboard.json`.
  final String key;
  final String label;

  static RiskProfile? fromKey(String key) {
    for (final p in values) {
      if (p.key == key) return p;
    }
    return null;
  }
}
