import 'package:flutter/material.dart';

/// Raw palette shared with the web dashboard (public/styles.css). Only the
/// theme reads these; widgets go through [QlColors] via `context.colors`.
abstract final class QlPalette {
  static const background = Color(0xFF070B12);
  static const card = Color(0xFF121B2B);
  static const border = Color(0x24789AD2); // rgba(120,160,210,.14)
  static const text = Color(0xFFE6EDF6);
  static const dim = Color(0xFF8AA0B8);
  static const dimmer = Color(0xFF5C7189);
  static const accent = Color(0xFF38E0A2);
  static const accent2 = Color(0xFF4F9CFF);
  static const red = Color(0xFFFF5D73);
  static const amber = Color(0xFFFFB454);
}

/// QuantLab's semantic colors, exposed as a [ThemeExtension] so every widget
/// reads them from the theme instead of repeating color literals.
@immutable
class QlColors extends ThemeExtension<QlColors> {
  const QlColors({
    required this.background,
    required this.card,
    required this.border,
    required this.strongBorder,
    required this.text,
    required this.dim,
    required this.dimmer,
    required this.accent,
    required this.accent2,
    required this.positive,
    required this.negative,
    required this.warning,
    required this.positiveDeep,
    required this.negativeDeep,
    required this.onPositive,
    required this.onNegative,
    required this.positiveTrack,
    required this.negativeTrack,
    required this.subtleFill,
    required this.trackFill,
    required this.panelFill,
    required this.panelBorder,
  });

  static const dark = QlColors(
    background: QlPalette.background,
    card: QlPalette.card,
    border: QlPalette.border,
    strongBorder: Color(0x66789AD2),
    text: QlPalette.text,
    dim: QlPalette.dim,
    dimmer: QlPalette.dimmer,
    accent: QlPalette.accent,
    accent2: QlPalette.accent2,
    positive: QlPalette.accent,
    negative: QlPalette.red,
    warning: QlPalette.amber,
    positiveDeep: Color(0xFF2BB787),
    negativeDeep: Color(0xFFE0385D),
    onPositive: Color(0xFF05261A),
    onNegative: Color(0xFF2B060D),
    positiveTrack: Color(0xFF1D6B4F),
    negativeTrack: Color(0xFF7A2C3C),
    subtleFill: Color(0x0F789AD2),
    trackFill: Color(0x1F789AD2),
    panelFill: Color(0x2812361B),
    panelBorder: Color(0x33405A78),
  );

  final Color background;
  final Color card;
  final Color border;
  final Color strongBorder;
  final Color text;
  final Color dim;
  final Color dimmer;
  final Color accent;
  final Color accent2;

  /// Buy / rising / gain.
  final Color positive;

  /// Sell / falling / loss.
  final Color negative;

  /// Neutral trend and the disclaimer rule.
  final Color warning;

  final Color positiveDeep;
  final Color negativeDeep;
  final Color onPositive;
  final Color onNegative;
  final Color positiveTrack;
  final Color negativeTrack;
  final Color subtleFill;
  final Color trackFill;
  final Color panelFill;
  final Color panelBorder;

  /// Translucent card surface used by every boxed section.
  Color get cardSurface => card.withValues(alpha: .72);

  @override
  QlColors copyWith({
    Color? background,
    Color? card,
    Color? border,
    Color? strongBorder,
    Color? text,
    Color? dim,
    Color? dimmer,
    Color? accent,
    Color? accent2,
    Color? positive,
    Color? negative,
    Color? warning,
    Color? positiveDeep,
    Color? negativeDeep,
    Color? onPositive,
    Color? onNegative,
    Color? positiveTrack,
    Color? negativeTrack,
    Color? subtleFill,
    Color? trackFill,
    Color? panelFill,
    Color? panelBorder,
  }) => QlColors(
    background: background ?? this.background,
    card: card ?? this.card,
    border: border ?? this.border,
    strongBorder: strongBorder ?? this.strongBorder,
    text: text ?? this.text,
    dim: dim ?? this.dim,
    dimmer: dimmer ?? this.dimmer,
    accent: accent ?? this.accent,
    accent2: accent2 ?? this.accent2,
    positive: positive ?? this.positive,
    negative: negative ?? this.negative,
    warning: warning ?? this.warning,
    positiveDeep: positiveDeep ?? this.positiveDeep,
    negativeDeep: negativeDeep ?? this.negativeDeep,
    onPositive: onPositive ?? this.onPositive,
    onNegative: onNegative ?? this.onNegative,
    positiveTrack: positiveTrack ?? this.positiveTrack,
    negativeTrack: negativeTrack ?? this.negativeTrack,
    subtleFill: subtleFill ?? this.subtleFill,
    trackFill: trackFill ?? this.trackFill,
    panelFill: panelFill ?? this.panelFill,
    panelBorder: panelBorder ?? this.panelBorder,
  );

  @override
  QlColors lerp(covariant ThemeExtension<QlColors>? other, double t) {
    if (other is! QlColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return QlColors(
      background: mix(background, other.background),
      card: mix(card, other.card),
      border: mix(border, other.border),
      strongBorder: mix(strongBorder, other.strongBorder),
      text: mix(text, other.text),
      dim: mix(dim, other.dim),
      dimmer: mix(dimmer, other.dimmer),
      accent: mix(accent, other.accent),
      accent2: mix(accent2, other.accent2),
      positive: mix(positive, other.positive),
      negative: mix(negative, other.negative),
      warning: mix(warning, other.warning),
      positiveDeep: mix(positiveDeep, other.positiveDeep),
      negativeDeep: mix(negativeDeep, other.negativeDeep),
      onPositive: mix(onPositive, other.onPositive),
      onNegative: mix(onNegative, other.onNegative),
      positiveTrack: mix(positiveTrack, other.positiveTrack),
      negativeTrack: mix(negativeTrack, other.negativeTrack),
      subtleFill: mix(subtleFill, other.subtleFill),
      trackFill: mix(trackFill, other.trackFill),
      panelFill: mix(panelFill, other.panelFill),
      panelBorder: mix(panelBorder, other.panelBorder),
    );
  }
}

extension QlThemeContext on BuildContext {
  /// The app's semantic colors. Falls back to [QlColors.dark] so widgets
  /// still render when pumped without the app theme (e.g. in tests).
  QlColors get colors => Theme.of(this).extension<QlColors>() ?? QlColors.dark;
}

/// Dark Material 3 theme with the QuantLab palette and component themes for
/// the horizon selector (SegmentedButton) and risk chips (ChoiceChip).
ThemeData buildAppTheme() {
  const c = QlColors.dark;
  // one font for every component (buttons and chips build their label
  // styles from typography defaults, not from textTheme)
  final base = ThemeData(
    brightness: Brightness.dark,
    useMaterial3: true,
    fontFamily: 'Roboto',
  );
  final pill = WidgetStateProperty.all<OutlinedBorder>(const StadiumBorder());

  return base.copyWith(
    scaffoldBackgroundColor: c.background,
    colorScheme: base.colorScheme.copyWith(
      primary: c.accent,
      secondary: c.accent2,
      surface: c.card,
      error: c.negative,
    ),
    textTheme: base.textTheme.apply(
      bodyColor: c.text,
      displayColor: c.text,
      fontFamily: 'Roboto',
    ),
    extensions: const [c],
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.accent),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.card,
      contentTextStyle: TextStyle(color: c.text, fontSize: 13),
      behavior: SnackBarBehavior.floating,
      actionTextColor: c.accent,
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        shape: pill,
        visualDensity: VisualDensity.standard,
        padding: WidgetStateProperty.all(
          const EdgeInsets.symmetric(vertical: 9),
        ),
        side: WidgetStateProperty.all(BorderSide(color: c.border)),
        backgroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? Color.alphaBlend(const Color(0x2E38E0A2), c.cardSurface)
              : c.cardSurface,
        ),
        foregroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected) ? c.text : c.dim,
        ),
        textStyle: WidgetStateProperty.all(
          const TextStyle(
            fontFamily: 'Roboto',
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
    ),
    chipTheme: ChipThemeData(
      shape: const StadiumBorder(),
      showCheckmark: false,
      backgroundColor: Colors.transparent,
      selectedColor: c.card,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      side: WidgetStateBorderSide.resolveWith(
        (states) => BorderSide(
          color: states.contains(WidgetState.selected)
              ? c.strongBorder
              : c.border,
        ),
      ),
      // A plain base style: ChoiceChip applies labelStyle without resolving
      // WidgetState, so a WidgetStateTextStyle here reached the label EMPTY
      // (no weight, size or color). The selected color is set per chip.
      labelStyle: TextStyle(
        fontFamily: 'Roboto',
        color: c.dim,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
    ),
  );
}
