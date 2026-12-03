import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/shopping_lists/domain/item_memory.dart';
import 'package:kinbo/features/shopping_lists/domain/quick_parser.dart';

Map<String, RememberedItem> _memory(List<RememberedItem> items) => {for (final i in items) ItemMemory.key(i.name)!: i};

void main() {
  final memory = _memory([
    const RememberedItem(name: 'পেঁয়াজ', quantity: 2, unit: 'kg', categoryId: 'vegetables', uses: 5, lastPrice: 240, priceQuantity: 2, priceUnit: 'kg'),
    const RememberedItem(name: 'ডিম', quantity: 2, unit: 'hali', categoryId: 'dairy_eggs', uses: 9),
    const RememberedItem(name: 'পেয়ারা', quantity: 1, unit: 'kg', categoryId: 'fruits', uses: 1),
    const RememberedItem(name: 'ব্যাটারি', quantity: 4, unit: 'pcs', categoryId: 'electronics', uses: 2),
  ]);

  ({String unit, num quantity, String category, num? price}) add(String text) {
    final p = QuickParser.parseDetailed(text);
    final d = ItemMemory.apply(p.draft, memory, hadQuantity: p.hadQuantity, hadUnit: p.hadUnit);
    return (unit: d.unit, quantity: d.quantity, category: d.categoryId, price: d.estimatedPrice);
  }

  test('the same item has the same key however it is written', () {
    expect(ItemMemory.key('ডিম'), ItemMemory.key(' ডিম '));
    expect(ItemMemory.key('Eggs'), ItemMemory.key('ডিম'));
    expect(ItemMemory.key(''), isNull);
    expect(ItemMemory.key('..'), isNull);
    expect(ItemMemory.key('a/b'), isNot(contains('/')));
  });

  test('nothing typed but the name: last amount, unit, category and price', () {
    final onions = add('পেঁয়াজ');
    expect((onions.quantity, onions.unit, onions.category, onions.price), (2, 'kg', 'vegetables', 240));
    final battery = add('ব্যাটারি');
    expect((battery.quantity, battery.unit, battery.category), (4, 'pcs', 'electronics'));
  });

  test('a typed amount or unit always wins', () {
    final more = add('৩ কেজি পেঁয়াজ');
    expect((more.quantity, more.unit, more.price), (3, 'kg', 360));
    final grams = add('৫০০ গ্রাম পেঁয়াজ');
    expect((grams.quantity, grams.unit, grams.price), (500, 'g', null));
    final amountOnly = add('৩ পেঁয়াজ');
    expect((amountOnly.quantity, amountOnly.unit), (3, 'kg'));
  });

  test('an amount with a remembered hali means pieces', () {
    final eggs = add('৫ ডিম');
    expect((eggs.quantity, eggs.unit), (5, 'pcs'));
    final usual = add('ডিম');
    expect((usual.quantity, usual.unit), (2, 'hali'));
  });

  test('unknown items are left as typed', () {
    final x = add('ঝাড়ু');
    expect((x.quantity, x.unit, x.price), (1, 'pcs', null));
  });

  test('suggestions while typing: remembered first, then built-in, none twice', () {
    final names = ItemMemory.complete('পে', memory, ['পেঁপে', 'পেঁয়াজ', 'পেয়ারা']);
    expect(names.first, 'পেঁয়াজ'); // used most
    expect(names.toSet().length, names.length);
    expect(names, containsAll(['পেঁয়াজ', 'পেয়ারা', 'পেঁপে']));
    expect(ItemMemory.complete('পে', memory, const [], onList: ['পেঁয়াজ']), isNot(contains('পেঁয়াজ')));
    expect(ItemMemory.complete('', memory, const []), isEmpty);
    expect(ItemMemory.complete('মরিচ', memory, ['মরিচ গুঁড়া', 'কাঁচা মরিচ']), ['মরিচ গুঁড়া', 'কাঁচা মরিচ']);
  });

  test('a remembered price is scaled to the new amount, in the same unit only', () {
    const m = RememberedItem(name: 'চাল', quantity: 5, unit: 'kg', categoryId: 'grocery', lastPrice: 350, priceQuantity: 5, priceUnit: 'kg');
    expect(m.priceFor(10, 'kg'), 700);
    expect(m.priceFor(2, 'pack'), isNull);
    expect(const RememberedItem(name: 'x', quantity: 1, unit: 'kg', categoryId: 'other').priceFor(1, 'kg'), isNull);
  });

  test('a remembered "pcs" gives way to the usual unit; other remembered units stay', () {
    final old = _memory([const RememberedItem(name: 'আদা', quantity: 1, unit: 'pcs', categoryId: 'vegetables', uses: 3)]);
    final p = QuickParser.parseDetailed('আদা');
    final d = ItemMemory.apply(p.draft, old, hadQuantity: p.hadQuantity, hadUnit: p.hadUnit);
    expect((d.quantity, d.unit), (1, 'kg'));
    expect(add('ব্যাটারি').unit, 'pcs'); // no usual unit: the remembered pcs stays
    expect(add('ডিম').unit, 'hali');
  });

  group('brands', () {
    final withBrands = _memory([
      const RememberedItem(name: 'চাল', quantity: 5, unit: 'kg', categoryId: 'grocery', uses: 8, brand: 'চাষী', brands: ['রশিদ', 'চাষী']),
      const RememberedItem(name: 'তেল', quantity: 1, unit: 'l', categoryId: 'grocery', uses: 3, brand: 'তীর', brands: ['তীর', 'রূপচাঁদা']),
      const RememberedItem(name: 'চানাচুর', quantity: 1, unit: 'pcs', categoryId: 'snacks', uses: 1, brand: 'Pran', brands: ['Pran']),
    ]);

    test("empty field: only this item's brands, the last used first", () {
      expect(ItemMemory.brandSuggestions('', 'চাল', withBrands), ['চাষী', 'রশিদ']);
      expect(ItemMemory.brandSuggestions('', 'ডাল', withBrands), isEmpty);
    });

    test("typing: this item's brands first, then other items' brands", () {
      expect(ItemMemory.brandSuggestions('র', 'চাল', withBrands), ['রশিদ', 'রূপচাঁদা']);
      expect(ItemMemory.brandSuggestions('pr', 'ডাল', withBrands), ['Pran']);
    });

    test('the brand already typed is not suggested again', () {
      expect(ItemMemory.brandSuggestions('চাষী', 'চাল', withBrands), isEmpty);
    });

    test('cleanBrand trims and drops empty', () {
      expect(ItemMemory.cleanBrand('  প্রাণ   আপ  '), 'প্রাণ আপ');
      expect(ItemMemory.cleanBrand('   '), isNull);
      expect(ItemMemory.cleanBrand(null), isNull);
      expect(ItemMemory.cleanBrand('x' * 50)!.length, 40);
    });
  });
}
