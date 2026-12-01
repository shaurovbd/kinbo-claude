import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/shopping_lists/domain/models.dart';

void main() {
  final now = DateTime(2026, 12, 15);

  test('bought offline on 30 Nov, synced 1 Dec: the stored November wins', () {
    expect(purchaseMonthFor('2026-11', DateTime(2026, 12, 1, 0, 5), now), '2026-11');
  });

  test('older purchases without a stored month use purchasedAt', () {
    expect(purchaseMonthFor(null, DateTime(2026, 10, 3), now), '2026-10');
  });

  test('a stale stored month far from purchasedAt is ignored', () {
    expect(purchaseMonthFor('2026-01', DateTime(2026, 12, 1), now), '2026-12');
  });

  test('a malformed stored month is ignored', () {
    expect(purchaseMonthFor('December', DateTime(2026, 12, 1), now), '2026-12');
    expect(purchaseMonthFor('2026-13', null, now), '2026-12');
  });

  test('purchasedAt not synced yet: stored month, else now', () {
    expect(purchaseMonthFor('2026-11', null, now), '2026-11');
    expect(purchaseMonthFor(null, null, now), '2026-12');
  });

  test('year boundary counts as one month apart', () {
    expect(purchaseMonthFor('2026-12', DateTime(2027, 1, 1), now), '2026-12');
  });
}
