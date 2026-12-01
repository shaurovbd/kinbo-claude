import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/insights/domain/home_summary.dart';
import 'package:kinbo/features/insights/domain/insights_repository.dart';
import 'package:kinbo/features/shopping_lists/domain/models.dart';

Expense _expense(num amount, DateTime? at) => Expense(
      id: '$amount$at',
      amount: amount,
      categoryId: 'grocery',
      productName: 'চাল',
      listName: 'বাজার',
      listId: 'l',
      purchasedAt: at,
    );

void main() {
  test('the week starts on Saturday', () {
    expect(weekStart(DateTime(2026, 12, 15, 9)), DateTime(2026, 12, 12)); // Tuesday
    expect(weekStart(DateTime(2026, 12, 12)), DateTime(2026, 12, 12)); // Saturday
    expect(weekStart(DateTime(2026, 12, 18, 23)), DateTime(2026, 12, 12)); // Friday
    expect(weekStart(DateTime(2026, 12, 1)), DateTime(2026, 11, 28)); // last month
  });

  test('weekTotals adds up by day and ignores other weeks', () {
    final now = DateTime(2026, 12, 15, 10);
    final totals = weekTotals([
      _expense(420, DateTime(2026, 12, 12, 0, 0)),
      _expense(100, DateTime(2026, 12, 12, 23, 59)),
      _expense(999, DateTime(2026, 12, 11, 23, 59)),
      _expense(890, DateTime(2026, 12, 15, 8)),
      _expense(10, null), // bought offline: counts today
    ], now);
    expect(totals, [520, 0, 0, 900, 0, 0, 0]);
  });

  test('spendSlices keeps the biggest three, in a fixed order, and sums the rest', () {
    const stats = MonthlyStats(
      totalSpent: 1000,
      byCategory: {'vegetables': 300, 'grocery': 200, 'spices': 400, 'electronics': 60, 'fruits': 40, 'other': -5},
      purchaseCount: 6,
    );
    final slices = spendSlices(stats, order: const ['grocery', 'fruits', 'vegetables', 'spices']);
    expect(slices.map((x) => x.categoryId), ['grocery', 'vegetables', 'spices', null]);
    expect(slices.last.amount, 100);
    expect(spendSlices(MonthlyStats.empty, order: const ['grocery']), isEmpty);
  });

  test('percentages add up to 100', () {
    expect(percentages([1, 1, 1]).reduce((a, b) => a + b), 100);
    expect(percentages([40, 30, 20, 10]), [40, 30, 20, 10]);
    expect(percentages([0, 0]), [0, 0]);
    expect(percentages([]), isEmpty);
  });
}
