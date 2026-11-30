import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/shopping_lists/domain/quick_parser.dart';

void main() {
  test('Bangla: "২ কেজি চাল"', () {
    final d = QuickParser.parse('২ কেজি চাল');
    expect(d.name, 'চাল');
    expect(d.quantity, 2);
    expect(d.unit, 'kg');
    expect(d.categoryId, 'grocery');
  });

  test('Bangla number word: "এক হালি ডিম"', () {
    final d = QuickParser.parse('এক হালি ডিম');
    expect(d.name, 'ডিম');
    expect(d.quantity, 1);
    expect(d.unit, 'hali');
    expect(d.categoryId, 'dairy_eggs');
  });

  test('English with unit stuck to number: "rice 2kg"', () {
    final d = QuickParser.parse('rice 2kg');
    expect(d.name, 'rice');
    expect(d.quantity, 2);
    expect(d.unit, 'kg');
  });

  test('plain name defaults to 1 piece, category other', () {
    final d = QuickParser.parse('ব্যাটারি');
    expect(d.name, 'ব্যাটারি');
    expect(d.quantity, 1);
    expect(d.unit, 'pcs');
    expect(d.categoryId, 'other');
  });

  test('decimal quantity: "১.৫ লিটার দুধ"', () {
    final d = QuickParser.parse('১.৫ লিটার দুধ');
    expect(d.quantity, 1.5);
    expect(d.unit, 'l');
    expect(d.name, 'দুধ');
  });
}
