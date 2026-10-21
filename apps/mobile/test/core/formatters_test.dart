import 'package:flutter_test/flutter_test.dart';
import 'package:quantlab_app/src/core/formatting/formatters.dart';

void main() {
  group('Fmt.percent', () {
    test('uses en_US decimals and signs positives', () {
      expect(Fmt.percent(0.0321), '+3.2%');
      expect(Fmt.percent(-0.0321), '-3.2%');
      expect(Fmt.percent(0), '0.0%');
    });

    test('supports unsigned output and custom decimals', () {
      expect(Fmt.percent(0.617647, decimals: 0, signed: false), '62%');
      expect(Fmt.percent(0.046413, signed: false), '4.6%');
      expect(Fmt.percent(12.5, decimals: 0), '+1,250%');
    });

    test('renders an em dash for missing or non-finite values', () {
      expect(Fmt.percent(null), '—');
      expect(Fmt.percent(double.nan), '—');
      expect(Fmt.percent(double.infinity), '—');
    });
  });

  group('Fmt.number', () {
    test('groups thousands with commas and drops decimals from 100 up', () {
      expect(Fmt.number(176011.4), '176,011');
      expect(Fmt.number(1234.5), '1,235');
      expect(Fmt.number(-2500), '-2,500');
    });

    test('keeps decimals below 100', () {
      expect(Fmt.number(5.0727), '5.07');
      expect(Fmt.number(14.25), '14.25');
      expect(Fmt.number(4.545, decimals: 1), '4.5');
    });

    test('renders an em dash for missing or non-finite values', () {
      expect(Fmt.number(null), '—');
      expect(Fmt.number(double.nan), '—');
    });
  });

  group('Fmt.date', () {
    test('formats as a US medium date', () {
      expect(Fmt.date(DateTime(2026, 7, 16)), 'Jul 16, 2026');
    });

    test('is empty when unknown', () {
      expect(Fmt.date(null), '');
    });
  });
}
