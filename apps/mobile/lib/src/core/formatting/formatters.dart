import 'package:intl/intl.dart';

/// Number and date formatting for the whole app (locale en_US).
///
/// Every formatter returns an em dash for missing or non-finite values, so
/// widgets never have to special-case gaps in the pipeline's data.
abstract final class Fmt {
  static const locale = 'en_US';
  static const missing = '—';

  static final _dateFormat = DateFormat.yMMMd(locale);

  /// Formats a ratio as a percentage: `0.0321` -> `+3.2%`.
  ///
  /// [signed] prefixes positive values with `+` (negatives always carry `-`).
  static String percent(num? ratio, {int decimals = 1, bool signed = true}) {
    if (ratio == null || !ratio.isFinite) return missing;
    final text = NumberFormat.decimalPercentPattern(
      locale: locale,
      decimalDigits: decimals,
    ).format(ratio);
    return signed && ratio > 0 ? '+$text' : text;
  }

  /// Formats a plain number with thousands separators. Values of 100 or
  /// more drop the decimals (`176,011`); smaller ones keep [decimals]
  /// (`5.07`).
  static String number(num? value, {int decimals = 2}) {
    if (value == null || !value.isFinite) return missing;
    final digits = value.abs() >= 100 ? 0 : decimals;
    return NumberFormat.decimalPatternDigits(
      locale: locale,
      decimalDigits: digits,
    ).format(value);
  }

  /// Formats a calendar date: `Jul 16, 2026`. Returns an empty string when
  /// the date is unknown.
  static String date(DateTime? value) =>
      value == null ? '' : _dateFormat.format(value);
}
