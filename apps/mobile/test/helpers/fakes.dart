import 'dart:async';

import 'package:quantlab_app/src/features/auth/domain/app_user.dart';
import 'package:quantlab_app/src/features/auth/domain/auth_repository.dart';
import 'package:quantlab_app/src/features/copilot/domain/portfolio.dart';
import 'package:quantlab_app/src/features/copilot/domain/portfolio_repository.dart';
import 'package:quantlab_app/src/features/dashboard/domain/dashboard_repository.dart';
import 'package:quantlab_app/src/features/dashboard/domain/dashboard_snapshot.dart';
import 'package:quantlab_app/src/features/oracle/domain/oracle_repository.dart';

/// Dashboard source whose behavior each test swaps via [onFetch].
class FakeDashboardRepository implements DashboardRepository {
  FakeDashboardRepository(this.onFetch);

  Future<DashboardSnapshot> Function() onFetch;
  int calls = 0;

  @override
  Future<DashboardSnapshot> fetchDashboard() {
    calls++;
    return onFetch();
  }
}

/// Counts Oracle requests; answers with [onRequest].
class FakeOracleRepository implements OracleRepository {
  FakeOracleRepository(this.onRequest);

  Future<String> Function(String prompt) onRequest;
  final prompts = <String>[];

  int get calls => prompts.length;

  @override
  Future<String> executionPlan(String prompt) {
    prompts.add(prompt);
    return onRequest(prompt);
  }
}

/// Auth whose state the test drives with [emit], like the Firebase SDK:
/// each subscriber first gets the current user, then every change.
class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository({this.user, this.signInError});

  final Exception? signInError;
  final _changes = StreamController<AppUser?>.broadcast();
  int signInCalls = 0;

  /// The current user; change it with [emit].
  AppUser? user;

  /// How many times the auth stream was subscribed to.
  int subscriptions = 0;

  /// Signs [next] in (or signs out, when null).
  void emit(AppUser? next) {
    user = next;
    _changes.add(next);
  }

  @override
  Stream<AppUser?> authStateChanges() {
    subscriptions++;
    // Subscribe to changes BEFORE replaying the current user (like the SDK):
    // with `yield user; yield* changes` an emit right after the first value
    // hits the broadcast stream before anyone listens, and is lost.
    StreamSubscription<AppUser?>? changes;
    late final StreamController<AppUser?> out;
    out = StreamController<AppUser?>(
      onListen: () {
        changes = _changes.stream.listen(out.add);
        out.add(user);
      },
      onCancel: () => changes?.cancel(),
    );
    return out.stream;
  }

  @override
  Future<void> signIn() async {
    signInCalls++;
    final error = signInError;
    if (error != null) throw error;
  }

  @override
  Future<void> signOut() async => emit(null);
}

/// Portfolio source whose answer each test swaps via [onFetch].
class FakePortfolioRepository implements PortfolioRepository {
  FakePortfolioRepository(Portfolio? portfolio)
    : onFetch = (() async => portfolio);

  Future<Portfolio?> Function() onFetch;
  int calls = 0;

  @override
  Future<Portfolio?> fetchPortfolio() {
    calls++;
    return onFetch();
  }
}
