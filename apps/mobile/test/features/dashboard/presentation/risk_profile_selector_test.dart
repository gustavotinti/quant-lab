import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/core/theme/app_theme.dart';
import 'package:quantlab_app/src/features/dashboard/presentation/widgets/risk_profile_selector.dart';

TextStyle _labelStyle(WidgetTester tester, String label) => tester
    .renderObject<RenderParagraph>(
      find.descendant(
        of: find.widgetWithText(ChoiceChip, label),
        matching: find.byType(RichText),
      ),
    )
    .text
    .style!;

void main() {
  // Regression: a WidgetStateTextStyle in chipTheme.labelStyle reached the
  // chip label empty (no font, weight, size or color).
  testWidgets('profile chips get the theme typography and selected color', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: buildAppTheme(),
          home: const Scaffold(body: RiskProfileSelector()),
        ),
      ),
    );

    final selected = _labelStyle(tester, 'Moderate');
    final other = _labelStyle(tester, 'Aggressive');
    const colors = QlColors.dark;

    for (final s in [selected, other]) {
      expect(s.fontFamily, 'Roboto');
      expect(s.fontWeight, FontWeight.w600);
      expect(s.fontSize, 13);
    }
    expect(selected.color, colors.text);
    expect(other.color, colors.dim);

    await tester.tap(find.text('Aggressive'));
    await tester.pump();
    expect(_labelStyle(tester, 'Aggressive').color, colors.text);
    expect(_labelStyle(tester, 'Moderate').color, colors.dim);
  });
}
