import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../../core/json/json_object.dart';
import '../domain/portfolio.dart';
import '../domain/portfolio_repository.dart';

/// Serves the bundled, illustrative portfolio shown by the web demo.
class AssetPortfolioRepository implements PortfolioRepository {
  const AssetPortfolioRepository({
    required this._bundle,
    this.assetPath = defaultAssetPath,
  });

  static const defaultAssetPath = 'assets/demo/sample_portfolio.json';

  final AssetBundle _bundle;
  final String assetPath;

  @override
  Future<Portfolio?> fetchPortfolio() async {
    try {
      final raw = await _bundle.loadString(assetPath);
      return Portfolio.fromJson(json.decode(raw));
    } on FormatException catch (e) {
      throw PortfolioLoadFailure(e);
    } on JsonContractException catch (e) {
      throw PortfolioLoadFailure(e);
    } on FlutterError catch (e) {
      // Asset missing from the bundle.
      throw PortfolioLoadFailure(e);
    }
  }
}
