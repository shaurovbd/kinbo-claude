import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/shopping_lists/domain/models.dart';
import 'package:kinbo/features/shopping_lists/domain/quick_parser.dart';

List<ProductDraft> pasted(String text) => QuickParser.parseMany(QuickParser.cleanPasted(text));

void main() {
  group('pasted lists', () {
    test('numbered Bangla list, one item per line', () {
      final items = pasted('বাজারের লিস্ট:\n১। আলু ২ কেজি\n২। ডিম ২ হালি\n৩) তেল ১ লিটার');
      expect([for (final d in items) d.name], ['আলু', 'ডিম', 'তেল']);
      expect([for (final d in items) d.unit], ['kg', 'hali', 'l']);
      expect(items.first.quantity, 2);
    });

    test('a copied WhatsApp message keeps only the text', () {
      final items = pasted('[10:15, 03/12/2026] মা: আলু ২ কেজি\n[10:16, 03/12/2026] মা: পেঁয়াজ ১ কেজি');
      expect([for (final d in items) d.name], ['আলু', 'পেঁয়াজ']);
    });

    test('an exported WhatsApp line keeps only the text', () {
      final items = pasted('03/12/2026, 10:15 - Mom: Onion 1 kg');
      expect(items.single.name, 'Onion');
      expect(items.single.unit, 'kg');
    });

    test('bullets, dashes, colons and emoji', () {
      final items = pasted('• চাল - ৫ কেজি\n- ডিম: ২ হালি\n✅ দুধ ১ লিটার 🥛');
      expect([for (final d in items) d.name], ['চাল', 'ডিম', 'দুধ']);
      expect(items.first.quantity, 5);
    });

    test('a decimal amount is not taken for numbering', () {
      final items = pasted('2.5 কেজি আলু');
      expect(items.single.quantity, 2.5);
      expect(items.single.name, 'আলু');
    });

    test('commas on one line still split', () {
      expect(pasted('চিনি, লবণ, আটা').length, 3);
    });

    test('blank lines and headings give nothing', () {
      expect(pasted('\n  \nShopping list:\n'), isEmpty);
    });
  });

  group('at the market', () {
    final now = DateTime(2026, 12, 3, 18);
    ShoppingList list(Map<String, DateTime> shoppers) => ShoppingList(
          id: 'l',
          name: 'বাজার',
          ownerId: 'a',
          memberIds: const ['a', 'b'],
          roles: const {'a': ListRole.owner, 'b': ListRole.editor},
          memberNames: const {'a': 'Asha', 'b': 'Bilal'},
          archived: false,
          estimatedTotal: 0,
          actualTotal: 0,
          itemCount: 0,
          purchasedCount: 0,
          shoppers: shoppers,
        );

    test('recent shoppers count, earliest first', () {
      final l = list({'b': now.subtract(const Duration(minutes: 5)), 'a': now.subtract(const Duration(minutes: 30))});
      expect(l.activeShoppers(now), ['a', 'b']);
    });

    test('an old mark runs out after three hours', () {
      final l = list({'a': now.subtract(const Duration(hours: 4))});
      expect(l.activeShoppers(now), isEmpty);
    });

    test('someone who left the list is not shown', () {
      final l = list({'z': now});
      expect(l.activeShoppers(now), isEmpty);
    });
  });
}
