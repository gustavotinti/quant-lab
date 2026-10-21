import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/features/dashboard/domain/horizon.dart';
import 'package:quantlab_app/src/features/dashboard/domain/ranked_plan.dart';
import 'package:quantlab_app/src/features/dashboard/domain/risk_profile.dart';
import 'package:quantlab_app/src/features/oracle/domain/oracle_prompt.dart';

import '../../../helpers/fixtures.dart';

void main() {
  test('builds the prompt from the same numbers the dashboard shows', () {
    final snapshot = loadDashboardFixture();
    final plan = rankOrders(snapshot, Horizon.short, RiskProfile.moderate);

    final prompt = buildOraclePrompt(
      snapshot: snapshot,
      horizon: Horizon.short,
      profile: RiskProfile.moderate,
      plan: plan,
    );

    expect(prompt, contains('HORIZON: Short term · PROFILE: Moderate.'));
    expect(prompt, contains('SUGGESTED CASH: 34%.'));
    expect(prompt, contains('"ticker":"DOT"'));
    expect(prompt, contains('"action":"sell"'));
    expect(prompt, contains('"accuracyPct":62'));
    expect(prompt, contains('"selicPct":14.25'));
    expect(prompt, contains('"totalSignals":26'));
    // Capped to the top orders.
    expect(
      RegExp('"asset"').allMatches(prompt).length,
      plan.orders.length.clamp(0, oracleMaxOrders),
    );
  });
}
