import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/core/utils/formatters.dart';

void main() {
  group('digits', () {
    test('toBnDigits converts ASCII digits', () {
      expect(toBnDigits('2026-11'), '২০২৬-১১');
    });
    test('toAsciiDigits converts Bengali digits and keeps other text', () {
      expect(toAsciiDigits('২ কেজি'), '2 কেজি');
    });
  });

  group('formatNumber (Bangladeshi grouping)', () {
    test('small numbers are not grouped', () {
      expect(formatNumber(950, bengaliDigits: false), '950');
    });
    test('thousands', () {
      expect(formatNumber(12450, bengaliDigits: false), '12,450');
    });
    test('lakh grouping', () {
      expect(formatNumber(123456, bengaliDigits: false), '1,23,456');
      expect(formatNumber(12345678, bengaliDigits: false), '1,23,45,678');
    });
    test('negative and Bengali digits', () {
      expect(formatNumber(-1200, bengaliDigits: true), '-১,২০০');
    });
  });

  test('formatTaka', () {
    expect(formatTaka(1275, bengaliDigits: true), '৳১,২৭৫');
  });

  test('formatQuantity drops useless decimals', () {
    expect(formatQuantity(2, bengaliDigits: false), '2');
    expect(formatQuantity(0.5, bengaliDigits: true), '০.৫');
  });

  test('parseNumber accepts both scripts and commas', () {
    expect(parseNumber('১,২৫০'), 1250);
    expect(parseNumber('৳ 99.5'), 99.5);
    expect(parseNumber(''), isNull);
    expect(parseNumber('abc'), isNull);
  });

  test('monthKey', () {
    expect(monthKey(DateTime(2026, 11, 30)), '2026-11');
  });
}
