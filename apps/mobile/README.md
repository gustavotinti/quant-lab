# QuantLab Flutter app (`quantlab_app`)

The Flutter client of [QuantLab](../../README.md), built from one codebase for
Android and the Web. It renders the ranked trade ideas the Dart pipeline
publishes in `dashboard.json`. It is a read-only client: it only reads data and
guides, and it never executes trades.

- Live (Flutter Web, embedded in the site): https://quantlab-lde.web.app/app/
- Android APK: https://quantlab-lde.web.app/QuantLab-v1.zip

## What the app shows

- **Header:** date of the latest official observation behind the numbers.
- **Horizon selector** (short / medium / long) and **risk profile selector**
  (conservative / moderate / aggressive). Both feed the ranked plan.
- **Macro strip:** real interest rates, inflation and curve indicators from the
  macro regime.
- **Orders:** the ranked BUY/SELL ideas for the selected horizon and profile,
  with historical accuracy. Each card expands to show expected return, sample
  size, conviction score, suggested leverage and the exit trigger. A cash box
  shows the share the profile keeps out of the market.
- **Oracle:** an AI execution plan for the current ranking (Gemini, Android
  only).
- **Peak Radar:** assets whose technical state historically preceded a turn,
  with the empirical probability and the number of analogs.
- **Copilot:** a read-only view of the owner's broker positions with leveraged
  P&L (Google sign-in and Firestore on Android; a labelled sample portfolio on
  the web).
- **System scoreboard:** the real hit rate and returns of orders issued live,
  scored by the pipeline.
- **Disclaimer:** not investment advice.

Pull-to-refresh reloads the dashboard. A failed refresh keeps the last data on
screen and offers Retry in a SnackBar, and a failed first load shows an error
view with a Retry button.

## Folder structure

```
lib/
  main.dart                      ProviderScope; Android-only overrides; web semantics
  src/
    app.dart                     MaterialApp + theme
    native_overrides.dart        Wires Firebase Auth/Firestore into providers (Android)
    core/
      config/app_config.dart     Build/platform config (kIsWeb, GEMINI_KEY, DASHBOARD_URL)
      formatting/formatters.dart Number, percent and date formatting (intl)
      json/json_object.dart      Typed JSON reader; throws JsonContractException
      network/http_client_provider.dart
      theme/app_theme.dart       Dark theme + QlColors ThemeExtension
      widgets/                   InfoBox, SectionTitle, SurfaceCard
    features/
      dashboard/
        data/http_dashboard_repository.dart
        domain/                  DashboardSnapshot, Opportunity, RadarSignal,
                                 MacroSnapshot, ModelPortfolio, Scoreboard,
                                 Horizon, RiskProfile, RankedPlan,
                                 DashboardRepository, DashboardFailure
        presentation/            DashboardPage, providers, widgets/ (one widget per file)
      copilot/
        data/                    FirestorePortfolioRepository, AssetPortfolioRepository (sample)
        domain/                  Portfolio, PortfolioRepository
        presentation/            CopilotSection, providers, sign-in/out buttons, PortfolioBox
      oracle/
        data/gemini_oracle_repository.dart
        domain/                  OracleRepository, OraclePrompt, OracleFailure
        presentation/            OracleAction, OracleSheet, providers
      auth/
        data/                    FirebaseAuthRepository, NoopAuthRepository
        domain/                  AppUser, AuthRepository, AuthFailure
        presentation/auth_providers.dart
assets/
  demo/sample_portfolio.json     Sample portfolio for the web demo
  icon/icon.png                  Launcher icon source
test/
  app_test.dart                  App smoke test
  core/                          Formatter tests
  features/                      Mirrors lib/src/features (data, domain, presentation)
  fixtures/dashboard.json        A trimmed real dashboard payload
  helpers/                       Fakes, fixture loader, pumpApp
web/
  index.html, manifest.json      Splash, boot-failure fallback, PWA metadata
  flutter_bootstrap.js           Custom loader (no Flutter service worker)
```

Every feature follows the same rule: `domain/` is plain Dart (models and
abstract repositories), `data/` implements the repositories against HTTP,
Firebase or Gemini, and `presentation/` holds the providers and widgets.
Widgets never touch `http`, Firebase or `kIsWeb` directly.

## State management (Riverpod)

| Provider | Type | Role |
|---|---|---|
| `appConfigProvider` | `Provider<AppConfig>` | Platform and build config, overridable in tests |
| `httpClientProvider` | `Provider<http.Client>` | Shared HTTP client (replaced by `MockClient` in tests) |
| `dashboardRepositoryProvider` | `Provider<DashboardRepository>` | HTTP implementation by default |
| `dashboardControllerProvider` | `AsyncNotifierProvider` | Loads the snapshot; `refresh()` keeps the old data on failure; no silent auto-retry |
| `selectedHorizonProvider`, `selectedRiskProfileProvider` | `NotifierProvider` | User selections |
| `rankedPlanProvider` | `Provider<RankedPlan?>` | Derived: orders for the current horizon and profile, recomputed only when an input changes |
| `firebaseReadyProvider` | `FutureProvider<bool>` | `false` by default (web, tests); Android overrides it with a timed-out Firebase init |
| `authRepositoryProvider`, `authStateProvider` | `Provider`, `StreamProvider` | Reactive auth; subscribes only once Firebase is ready |
| `portfolioRepositoryProvider`, `livePortfolioProvider` | `Provider`, `FutureProvider` | Owner's portfolio, re-fetched when the user changes |
| `samplePortfolioProvider` | `FutureProvider` | Bundled sample portfolio for the web demo |
| `oracleRepositoryProvider` | `Provider<OracleRepository>` | Gemini implementation |

Android wiring happens in one place, `nativeOverrides()`, applied in
`main.dart` only when `!kIsWeb`. Because `kIsWeb` is a compile-time constant,
the Firebase code is tree-shaken out of the web build.

## How it consumes `dashboard.json`

The pipeline (`apps/lab_cli`, `lab publish`) writes `dashboard.json` every
~2 hours and Firebase Hosting serves it at
`https://quantlab-lde.web.app/data/dashboard.json`.

1. `HttpDashboardRepository` GETs the URL with a timeout and decodes the bytes
   as UTF-8.
2. `DashboardSnapshot.fromJson` parses it into immutable models through
   `JsonObject`, which checks every field's type.
3. Transport, HTTP-status and contract errors become typed `DashboardFailure`s
   (`DashboardNetworkFailure`, `DashboardHttpFailure`,
   `DashboardFormatFailure`), which the UI turns into an error view with Retry.

The app never recomputes the quant policy. Allocation weights, leverage and
cash per profile come precomputed from the engine's `PortfolioSizer`; the app
only selects, formats and displays them.

To use another dashboard (a local `lab publish` output served over HTTP, for
example):

```bash
flutter run -d chrome --dart-define=DASHBOARD_URL=http://localhost:8080/data/dashboard.json
```

## Web vs Android

| | Web (`/app/`) | Android |
|---|---|---|
| Dashboard, radar, scoreboard | Yes | Yes |
| Firebase | Never initialized | Initialized in the background (6 s timeout); never blocks the first frame |
| Copilot | Labelled **sample portfolio** (`assets/demo/`) | Google Sign-In + Firestore `private/portfolio` (owner only) |
| Oracle (Gemini) | Not available; a note says it runs on Android | Available when built with a key |
| API keys in the build | None; the key constant is folded to `''` at compile time | Only what you pass with `--dart-define` |

The web build is an honest demo. There is no sign-in button that cannot work,
no key and no Firebase SDK download.

## Build

### Web (served under `/app/` of the site)

```bash
cd apps/mobile
flutter build web --release --base-href /app/
# then copy build/web/ to ../../public/app/ and deploy Firebase Hosting
```

`--base-href /app/` is required because the site serves the app from a
subfolder. On Windows Git Bash, MSYS rewrites `/app/` into a Windows path: use
PowerShell, or prefix the command with `MSYS_NO_PATHCONV=1`.

### Android

```bash
cd apps/mobile
flutter build apk --release --dart-define=GEMINI_KEY=<your-key>
```

- `android/app/google-services.json` configures Firebase (project
  `quantlab-lde`).
- The Oracle is enabled only when `GEMINI_KEY` is provided. **Never commit
  keys.** Values passed with `--dart-define` are compiled into the binary and
  can be extracted from the APK, so this is a stopgap: restrict the key to the
  Android package and SHA-1 fingerprint. The target setup is Firebase AI Logic
  with App Check, where no key ships to the client.
- The Gemini key is sent in the `x-goog-api-key` header, not in the URL.

## Tests

```bash
cd apps/mobile
flutter test                 # 91 tests
flutter analyze
dart format --output=none --set-exit-if-changed lib test
```

- **Unit:** JSON contract parsing (`DashboardSnapshot`, `Portfolio`), ranked
  plan selection, formatters, Oracle prompt.
- **Repositories:** `HttpDashboardRepository` and `GeminiOracleRepository`
  against `package:http/testing.dart` `MockClient` (success, HTTP status
  errors, transport errors, invalid JSON and contract mismatches, and the key
  sent in a header rather than the URL).
- **Widget:** dashboard loading/error/data states, Retry, horizon and profile
  switching, a failed refresh keeping the data, expanded state following the
  asset, the web vs Android Copilot, and the Oracle sheet (exactly one request
  across rebuilds).

Tests run with fake repositories through provider overrides (see
`test/helpers/`), with no network or Firebase. CI runs these checks on every
push ([`.github/workflows/ci.yml`](../../.github/workflows/ci.yml)).

Lints: `flutter_lints` plus `strict-casts`, `strict-inference`,
`strict-raw-types` and extra rules in `analysis_options.yaml`.
