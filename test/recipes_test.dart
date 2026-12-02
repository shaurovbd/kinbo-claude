import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/core/constants/catalog.dart';
import 'package:kinbo/features/shopping_lists/domain/recipes.dart';

void main() {
  test('every recipe is complete and uses known units and categories', () {
    final ids = <String>{};
    for (final r in Recipes.all) {
      expect(ids.add(r.id), isTrue, reason: 'duplicate id ${r.id}');
      expect(r.bn, isNotEmpty);
      expect(r.en, isNotEmpty);
      expect(r.serves, greaterThan(0));
      expect(r.items, isNotEmpty);
      for (final i in r.items) {
        expect(Catalog.units.containsKey(i.unit), isTrue, reason: '${r.id}: ${i.bn} unit ${i.unit}');
        expect(Catalog.categories.any((c) => c.id == i.categoryId), isTrue, reason: '${r.id}: ${i.bn}');
        expect(i.quantity, greaterThan(0));
      }
    }
    expect(Recipes.byId('polao'), same(Recipes.polao));
    expect(Recipes.byId('nope'), isNull);
  });

  test('amounts scale with people and round to what a shop sells', () {
    expect(scaleQuantity(1.5, 'kg', 1), 1.5);
    expect(scaleQuantity(1.5, 'kg', 2), 3);
    expect(scaleQuantity(1, 'kg', 0.5), 0.5);
    expect(scaleQuantity(0.5, 'kg', 0.3), 0.25); // never below one step
    expect(scaleQuantity(100, 'g', 1.5), 150);
    expect(scaleQuantity(25, 'g', 1.5), 50); // 37.5 → 50 (steps of 25)
    expect(scaleQuantity(1, 'pcs', 1.5), 2);
    expect(scaleQuantity(1, 'hali', 0.25), 1);
    expect(scaleQuantity(0.25, 'l', 2), 0.5);
  });

  test('a recipe for 8 has twice the amounts of one for 4', () {
    final four = Recipes.chickenBiryani.drafts(bangla: true, people: 4);
    final eight = Recipes.chickenBiryani.drafts(bangla: true, people: 8);
    expect(four.first.name, 'বাসমতি চাল');
    expect(four.first.quantity, 1);
    expect(eight.first.quantity, 2);
    expect(Recipes.chickenBiryani.drafts(bangla: false, people: 4).first.name, 'Basmati rice');
  });

  test('item names for typing suggestions are unique', () {
    final names = Recipes.itemNames(bangla: true).toList();
    expect(names.toSet().length, names.length);
    expect(names, contains('পেঁয়াজ'));
  });
}
