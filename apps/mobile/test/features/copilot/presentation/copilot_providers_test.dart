import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/features/copilot/domain/portfolio.dart';
import 'package:quantlab_app/src/features/copilot/presentation/copilot_providers.dart';

import '../../../helpers/fakes.dart';

const _ownerPortfolio = Portfolio(
  positions: [
    Position(
      name: 'Gold',
      isBuy: false,
      leverage: 2,
      openRate: 100,
      currentRate: 95,
    ),
  ],
);

void main() {
  group('livePortfolioProvider', () {
    late FakePortfolioRepository portfolios;
    late ProviderContainer container;

    setUp(() {
      portfolios = FakePortfolioRepository(_ownerPortfolio);
      container = ProviderContainer.test(
        overrides: [portfolioRepositoryProvider.overrideWithValue(portfolios)],
      );
    });

    test('is dropped from memory once nothing shows it (sign-out)', () async {
      final sub = container.listen(livePortfolioProvider('owner'), (_, _) {});
      expect(
        await container.read(livePortfolioProvider('owner').future),
        _ownerPortfolio,
      );

      sub.close();
      await container.pump();

      expect(container.exists(livePortfolioProvider('owner')), isFalse);
    });

    test(
      "another account never exposes the previous account's value",
      () async {
        final owner = container.listen(
          livePortfolioProvider('owner'),
          (_, _) {},
        );
        await container.read(livePortfolioProvider('owner').future);
        owner.close();

        final visitorLoad = Completer<Portfolio?>();
        portfolios.onFetch = () => visitorLoad.future;
        final seen = <AsyncValue<Portfolio?>>[];
        final visitor = container.listen(
          livePortfolioProvider('visitor'),
          (_, next) => seen.add(next),
          fireImmediately: true,
        );

        expect(visitor.read().isLoading, isTrue);
        expect(visitor.read().hasValue, isFalse);

        visitorLoad.complete(null);
        await container.read(livePortfolioProvider('visitor').future);

        expect(seen.map((s) => s.value), everyElement(isNull));
        expect(visitor.read(), const AsyncData<Portfolio?>(null));
      },
    );

    test('invalidating the family re-fetches (the Refresh action)', () async {
      container.listen(livePortfolioProvider('owner'), (_, _) {});
      await container.read(livePortfolioProvider('owner').future);
      expect(portfolios.calls, 1);

      container.invalidate(livePortfolioProvider);
      await container.read(livePortfolioProvider('owner').future);

      expect(portfolios.calls, 2);
    });
  });
}
