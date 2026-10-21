import 'dart:convert';
import 'dart:io';

import 'package:quantlab_app/src/features/dashboard/domain/dashboard_snapshot.dart';

/// A trimmed copy of the real `public/data/dashboard.json` published by
/// `lab publish` (charts and heavy evidence fields removed).
String readDashboardFixture() =>
    File('test/fixtures/dashboard.json').readAsStringSync();

Object? decodeDashboardFixture() => json.decode(readDashboardFixture());

DashboardSnapshot loadDashboardFixture() =>
    DashboardSnapshot.fromJson(decodeDashboardFixture());

/// The bundled web-demo portfolio asset.
String readSamplePortfolioAsset() =>
    File('assets/demo/sample_portfolio.json').readAsStringSync();
