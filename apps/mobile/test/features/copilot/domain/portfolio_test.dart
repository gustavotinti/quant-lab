import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/core/json/json_object.dart';
import 'package:quantlab_app/src/features/copilot/data/asset_portfolio_repository.dart';
import 'package:quantlab_app/src/features/copilot/domain/portfolio.dart';
import 'package:quantlab_app/src/features/copilot/domain/portfolio_repository.dart';

import '../../../helpers/fixtures.dart';

Position _position({
  required bool isBuy,
  double? open = 100,
  double? current = 110,
  int leverage = 1,
}) => Position(
  name: 'X',
  isBuy: isBuy,
  leverage: leverage,
  openRate: open,
  currentRate: current,
);

/// Serves one in-memory string, like the real bundle would.
class _StringBundle extends CachingAssetBundle {
  _StringBundle(this.content);

  final String? content;

  @override
  Future<ByteData> load(String key) async {
    final content = this.content;
    if (content == null) throw FlutterError('Unable to load asset: $key');
    return ByteData.sublistView(Uint8List.fromList(utf8.encode(content)));
  }
}

void main() {
  group('Position.leveragedPnl', () {
    test('long: price move times leverage', () {
      expect(
        _position(isBuy: true, leverage: 2).leveragedPnl,
        closeTo(0.2, 1e-12),
      );
    });

    test('short gains when the price falls', () {
      expect(
        _position(isBuy: false, current: 90, leverage: 5).leveragedPnl,
        closeTo(0.5, 1e-12),
      );
    });

    test('short loses when the price rises', () {
      expect(
        _position(isBuy: false, current: 110).leveragedPnl,
        closeTo(-0.1, 1e-12),
      );
    });

    test('is unknown without both quotes or with a zero open rate', () {
      expect(_position(isBuy: true, open: null).leveragedPnl, isNull);
      expect(_position(isBuy: true, current: null).leveragedPnl, isNull);
      expect(_position(isBuy: true, open: 0).leveragedPnl, isNull);
    });
  });

  group('Portfolio.fromJson', () {
    test('parses the Firestore document shape', () {
      final portfolio = Portfolio.fromJson(const {
        'atualizadoEm': '2026-07-19T20:57:43Z',
        'posicoes': [
          {
            'nome': 'Gold',
            'isBuy': true,
            'openRate': 3400,
            'currentRate': 3468,
            'leverage': 2,
          },
        ],
      });
      expect(portfolio.isSample, isFalse);
      expect(portfolio.updatedAt, DateTime.utc(2026, 7, 19, 20, 57, 43));
      expect(portfolio.positions.single.name, 'Gold');
      expect(portfolio.positions.single.leveragedPnl, closeTo(0.04, 1e-12));
    });

    test('rejects a malformed position list', () {
      expect(
        () => Portfolio.fromJson(const {'posicoes': 'none'}),
        throwsA(isA<JsonContractException>()),
      );
    });
  });

  group('AssetPortfolioRepository', () {
    test('loads the bundled sample, flagged as sample data', () async {
      final repo = AssetPortfolioRepository(
        bundle: _StringBundle(readSamplePortfolioAsset()),
      );

      final portfolio = (await repo.fetchPortfolio())!;

      expect(portfolio.isSample, isTrue);
      expect(portfolio.positions, isNotEmpty);
    });

    test('reports a missing or malformed asset as PortfolioLoadFailure', () {
      expect(
        AssetPortfolioRepository(bundle: _StringBundle(null)).fetchPortfolio(),
        throwsA(isA<PortfolioLoadFailure>()),
      );
      expect(
        AssetPortfolioRepository(bundle: _StringBundle('[')).fetchPortfolio(),
        throwsA(isA<PortfolioLoadFailure>()),
      );
    });
  });
}
