# QuantLab

**A Flutter + Dart investment-research app: a pure-Dart quant engine turns
official public data into ranked, statistically validated trade ideas, and a
Flutter client (Android + Web) presents them.**

[![CI](https://github.com/gustavotinti/quant-lab/actions/workflows/ci.yml/badge.svg)](https://github.com/gustavotinti/quant-lab/actions/workflows/ci.yml)
[![Flutter](https://img.shields.io/badge/Flutter-3.44-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.12-0175C2?logo=dart&logoColor=white)](https://dart.dev)

**Live dashboard:** https://quantlab-lde.web.app ·
**Live Flutter app:** https://quantlab-lde.web.app/app/ ·
**Android APK:** https://quantlab-lde.web.app/QuantLab-v1.zip

> QuantLab only reads official public data and GUIDES; it NEVER executes
> trades.

## Screenshots

| Flutter app (`/app/`) | Flutter app — orders & radar | Website — live signals |
|---|---|---|
| ![QuantLab Flutter app: macro strip and ranked orders](docs/images/flutter-app.png) | ![QuantLab Flutter app scrolled to the orders](docs/images/flutter-app-2.png) | ![QuantLab website with the live strongest signals](docs/images/dashboard.png) |

<sub>Flutter screenshots are rendered from the real widget tree with the live `dashboard.json`, not mockups.</sub>

## Flutter highlights

The Flutter client lives in [`apps/mobile`](apps/mobile) (details in its
[README](apps/mobile/README.md)).

- **Feature-first architecture:** `lib/src/features/{dashboard,copilot,oracle,auth}`,
  each split into `data/`, `domain/` and `presentation/`, plus a small `core/`
  (config, theme, formatting, JSON helpers, shared widgets).
- **Riverpod for state:** an `AsyncNotifier` owns the dashboard's
  loading/error/data states, derived providers recompute the ranked plan only
  when the horizon or risk profile changes, and a `StreamProvider` exposes
  reactive auth state.
- **Typed models, parsed at the boundary:** `dashboard.json` becomes immutable
  models (`DashboardSnapshot`, `Opportunity`, `RadarSignal`, `Scoreboard`...)
  inside the repository. Malformed JSON surfaces as a typed failure with a
  Retry button, never as a red error screen.
- **Repository interfaces with fakes:** `DashboardRepository`,
  `AuthRepository`, `PortfolioRepository` and `OracleRepository` are abstract.
  HTTP, Firebase and Gemini implementations are injected through providers,
  and tests swap them for fakes.
- **Unit and widget tests:** 91 Flutter tests covering models, formatters,
  repositories (with `MockClient`), the dashboard page states, the Copilot and
  the Oracle sheet.
- **CI:** every push and pull request runs format, analyze and test for the
  Flutter app and the Dart packages ([`ci.yml`](.github/workflows/ci.yml)).
- **One codebase, two targets:** the same app ships as an Android APK and as a
  Flutter Web (CanvasKit) build embedded in the site at `/app/`, with a custom
  `flutter_bootstrap.js` and a boot-failure fallback.
- **Honest web demo mode:** the web build never initializes Firebase and
  never contains an API key. The Copilot shows a clearly labelled sample
  portfolio, and Google sign-in, the live portfolio and the AI Oracle are
  Android-only.

## Architecture

```mermaid
flowchart LR
    subgraph sources["Official public data"]
        BCB["Brazil Central Bank (SGS)"]
        YF["Yahoo Finance (exchange prices)"]
        FRED["FRED (optional key)"]
    end

    subgraph domain["packages/ (pure Dart, pub workspace)"]
        core["core<br/>TimeSeries, ports, Result"]
        stats["stats<br/>correlation, OLS, Sharpe, BH-FDR"]
        md["market_data<br/>BCB / Yahoo / FRED adapters"]
        engine["engine<br/>signals, backtests, radar,<br/>sizing, track record"]
    end

    cli["apps/lab_cli<br/>lab update, lab publish"]
    json[("dashboard.json<br/>(JSON contract)")]

    subgraph clients["Clients (read-only)"]
        web["public/<br/>web dashboard (PWA)"]
        flutter["apps/mobile<br/>Flutter app (Android + Web)"]
    end

    subgraph firebase["Firebase (quantlab-lde)"]
        hosting["Hosting"]
        firestore["Firestore<br/>track record, private portfolio"]
    end

    gha["GitHub Actions cron<br/>(every 2h)"]

    sources --> md
    md --> core
    engine --> core
    engine --> stats
    md --> cli
    engine --> cli
    cli --> json
    cli --> firestore
    json --> hosting
    hosting --> web
    hosting --> flutter
    firestore -.->|"Copilot (Android, signed in)"| flutter
    gha --> cli
    gha --> hosting
```

The dependency rule points inward: `core` depends on nothing, infrastructure
adapters implement ports defined in the domain, and every statistical formula
lives in exactly one tested place in `stats`. The clients never recompute the
recommendation policy; they render what the pipeline published.

## What it does

QuantLab reads official public data and GUIDES; it NEVER executes trades.
Every hypothesis must come only from objective, public and historically
verifiable data: no news, opinions, influencers or "experts". The engine
measures, tests hypotheses and computes probabilities from historical
evidence, and no result reaches the user before the system tries to destroy it
with out-of-sample validation.

- **55 official indicators, no paid data:** Brazil Central Bank series (Selic,
  CDI, IPCA, IGP-M, PTAX, unemployment, reserves, monetary base...) and global
  markets via Yahoo Finance (equity indices, metals, energy and grains, crypto,
  FX majors, DXY, US 10-year Treasury). US/ECB rates from FRED are added when a
  free FRED key is configured.
- **Statistically honest by design:** hypotheses are mined across every
  indicator pair with 1-6 month lags (Spearman + t-significance), filtered with
  a Benjamini-Hochberg false-discovery-rate correction over the whole test
  universe, trained on 70% of history and kept only if they survive the
  remaining 30%.
- **Quantified uncertainty:** 90% confidence intervals for the Sharpe ratio via
  moving-block bootstrap, and walk-forward validation across 3 independent
  windows in every backtest.
- **Actionable ranking:** what to buy or short now, per horizon, with
  historical directional accuracy, expected return (median of analog
  scenarios), estimated stop, exit trigger and position sizing at a fixed risk
  per trade. Leverage (half-Kelly capped by a 15% volatility target) is
  suggested only when out-of-sample evidence supports it.
- **Peak Radar:** k-nearest-neighbour analogs over a 7-measure technical state
  estimate the probability of a turn within 21 days.
- **Live track record:** every published order is logged to Firestore and
  scored against realized prices, so the "System scoreboard" shows the real hit
  rate of live-issued signals, not a backtest.
- **AI Oracle (Gemini):** turns the ranked plan into an execution plan and is
  constrained to use only the numbers the engine computed.

## Tech stack

| Layer | Technology |
|---|---|
| Mobile + web client | Flutter 3.44 (Dart 3.12), Riverpod 3, `http`, `intl`, Material 3 |
| Auth + data (Android) | Firebase Auth (Google Sign-In), Cloud Firestore |
| Quant engine | Pure Dart 3.12 pub workspace, no platform dependencies |
| Pipeline | `lab_cli` (Dart CLI) on a GitHub Actions cron |
| Hosting | Firebase Hosting (`quantlab-lde`), installable PWA with service worker |
| AI | Gemini 2.5 Flash (Oracle) |
| Quality | `flutter_lints` + strict analyzer modes, unit/widget tests, CI on every push |

## Repository layout

```
apps/
  mobile/        Flutter app (Android + Web) - see apps/mobile/README.md
  lab_cli/       Dart CLI: update series, run the engine, publish dashboard.json
packages/
  core/          Pure domain: TimeSeries, Indicator, ports, Result
  stats/         Math, each formula in one tested place (correlation, OLS,
                 drawdown, Sharpe/Sortino, multiple-testing correction)
  market_data/   Infrastructure: BCB SGS, Yahoo and FRED adapters, catalog,
                 file persistence
  engine/        Signals, macro regime, backtests, opportunities, radar,
                 leverage, portfolio sizing, hypothesis lab, track record
public/          Web dashboard (vanilla JS PWA); public/app/ holds the compiled
                 Flutter Web build
docs/            Methodology, architecture and Firebase notes (Portuguese)
.github/         CI and the scheduled data pipeline
```

## Run locally

Requires the Flutter SDK 3.44 (which bundles Dart 3.12).

```bash
# Dart engine + CLI (from the repo root)
dart pub get
dart run lab_cli:lab update        # fetch/update the official series
dart run lab_cli:lab recommend     # actionable ranking with accuracy %
dart run lab_cli:lab radar         # Peak Radar
dart run lab_cli:lab macro         # macroeconomic regime
dart run lab_cli:lab hypotheses discover
dart run lab_cli:lab analyze ibovespa    # per-asset deep dive
dart run lab_cli:lab publish       # writes public/data/dashboard.json

# Flutter app (reads the live dashboard.json by default)
cd apps/mobile
flutter pub get
flutter run -d chrome
```

To point the app at another dashboard, pass
`--dart-define=DASHBOARD_URL=<url>`.

## Tests

183 automated tests:

| Suite | Tests | Command |
|---|---|---|
| `packages/stats` | 31 (known-value tests for every formula) | `cd packages/stats && dart test` |
| `packages/engine` | 61 (planted-signal tests, sizing policy, radar, track record) | `cd packages/engine && dart test` |
| `apps/mobile` | 91 (unit + widget) | `cd apps/mobile && flutter test` |

CI ([`ci.yml`](.github/workflows/ci.yml)) runs `dart analyze --fatal-infos` and
the package tests, plus `dart format`, `flutter analyze` and `flutter test` for
the app, on every push and pull request to `master`.

## Data pipeline

[`atualizar.yml`](.github/workflows/atualizar.yml) runs every 2 hours on
GitHub Actions, with no always-on server and no paid infrastructure:

1. `dart test` in `packages/engine`. A failing engine stops the run, so nothing
   is published.
2. `lab update` fetches the official series, and `lab publish` runs the engine
   and writes `public/data/dashboard.json` (the contract both clients read).
   It also records the day's orders in Firestore for the track record.
3. `firebase deploy --only hosting` publishes the site. The web dashboard
   polls `dashboard.json` every 5 minutes, and the Flutter app reloads it with
   pull-to-refresh.

## Methodology

- [docs/METODOLOGIA.md](docs/METODOLOGIA.md): signals, opportunity score,
  backtests, accuracy, leverage, Peak Radar, analog scenarios, hypothesis lab
  and known limitations.
- [docs/ARQUITETURA.md](docs/ARQUITETURA.md): architecture principles, layers
  and recorded decisions.
- [docs/FIREBASE.md](docs/FIREBASE.md): Firebase setup, deployment and how API
  keys are handled.

These documents are in Portuguese.

## Disclaimer

This software produces statistics derived from public data. **It is not
investment advice.** Past performance does not guarantee future results.
Leverage can produce losses exceeding invested capital. Personal use, at the
user's own risk.
