/// Investment horizon. [key] is the wire name used by `dashboard.json`
/// (the pipeline's schema is Portuguese); [label] is what the UI shows.
enum Horizon {
  short('curto', 'Short'),
  medium('medio', 'Medium'),
  long('longo', 'Long');

  const Horizon(this.key, this.label);

  final String key;
  final String label;

  static Horizon? fromKey(String key) {
    for (final h in values) {
      if (h.key == key) return h;
    }
    return null;
  }
}
