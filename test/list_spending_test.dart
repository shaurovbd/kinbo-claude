import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/core/l10n/app_strings.dart';
import 'package:kinbo/features/shopping_lists/domain/models.dart';

Product _p(String id, {bool bought = true, String? by, num? est, num? actual}) => Product(
      id: id,
      name: id,
      quantity: 1,
      unit: 'pcs',
      categoryId: 'other',
      isPurchased: bought,
      addedBy: 'me',
      addedByName: 'Me',
      estimatedPrice: est,
      actualPrice: actual,
      purchasedBy: bought ? by : null,
    );

void main() {
  group('spendingByMember', () {
    test('adds up bought items per buyer, actual price before estimate', () {
      final split = spendingByMember([
        _p('a', by: 'me', est: 100, actual: 120),
        _p('b', by: 'me', est: 80),
        _p('c', by: 'rahim', est: 500),
        _p('d', bought: false, est: 999),
      ]);
      expect({for (final e in split) e.key: e.value}, {'me': 200, 'rahim': 500});
    });

    test('puts the given person first, then the biggest spender', () {
      final split = spendingByMember([
        _p('a', by: 'x', est: 50),
        _p('b', by: 'y', est: 300),
        _p('c', by: 'me', est: 10),
      ], first: 'me');
      expect(split.map((e) => e.key), ['me', 'y', 'x']);
    });

    test('skips items without a buyer or a price', () {
      expect(spendingByMember([_p('a', by: null, est: 50), _p('b', by: 'me')]), isEmpty);
    });
  });

  test('a solo list says spent, a shared one says spent together', () {
    const bn = AppStrings(true);
    const en = AppStrings(false);
    expect(bn.listSpent(false, '৳৫০০'), 'খরচ ৳৫০০');
    expect(bn.listSpent(true, '৳৫০০'), 'সবাই মিলে খরচ ৳৫০০');
    expect(en.listSpent(true, '৳500'), 'Spent together ৳500');
  });
}
