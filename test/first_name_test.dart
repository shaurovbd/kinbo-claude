import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/core/utils/formatters.dart';

void main() {
  test('the name people call someone by', () {
    expect(firstName('Hasan Zakaria'), 'Hasan');
    expect(firstName('  Ataul   Haque '), 'Ataul');
    expect(firstName('Md. Rahim Uddin'), 'Rahim');
    expect(firstName('MD RAHIM'), 'RAHIM');
    expect(firstName('মোঃ করিম'), 'করিম');
    expect(firstName('নাবিলা'), 'নাবিলা');
    expect(firstName('Md.'), 'Md.'); // only a title: keep it
    expect(firstName(''), '');
  });
}
