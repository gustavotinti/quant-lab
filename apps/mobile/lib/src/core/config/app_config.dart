import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Gemini key for the Oracle, injected at build time with
/// `--dart-define=GEMINI_KEY=...` (never committed to source).
///
/// On web it is folded to an empty string at compile time, so a key passed
/// by mistake to a web build can never end up in `main.dart.js`.
const String compiledGeminiApiKey = kIsWeb
    ? ''
    : String.fromEnvironment('GEMINI_KEY');

/// The dashboard the pipeline publishes every ~2h. The app is a
/// presentation client: every number it shows is computed upstream.
const String defaultDashboardUrl = String.fromEnvironment(
  'DASHBOARD_URL',
  defaultValue: 'https://quantlab-lde.web.app/data/dashboard.json',
);

/// Platform and build configuration, injected so widgets and tests never
/// read `kIsWeb` or `String.fromEnvironment` directly.
@immutable
class AppConfig {
  const AppConfig({
    required this.isWeb,
    required this.geminiApiKey,
    required this.dashboardUri,
  });

  factory AppConfig.fromEnvironment() => AppConfig(
    isWeb: kIsWeb,
    geminiApiKey: compiledGeminiApiKey,
    dashboardUri: Uri.parse(defaultDashboardUrl),
  );

  /// True for the embedded Flutter Web demo. Firebase is never initialized
  /// there; the Copilot renders bundled sample data instead.
  final bool isWeb;

  final String geminiApiKey;

  final Uri dashboardUri;

  /// The Oracle calls Gemini directly and only runs in the Android app.
  bool get oracleAvailable => !isWeb && geminiApiKey.isNotEmpty;
}

final appConfigProvider = Provider<AppConfig>(
  (ref) => AppConfig.fromEnvironment(),
);
