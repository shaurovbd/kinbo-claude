import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/insights/domain/insights_repository.dart';
import 'package:kinbo/features/insights/presentation/insights_providers.dart';
import 'package:kinbo/features/shopping_lists/domain/models.dart';

void main() {
  test('budgetUsage', () {
    const stats = MonthlyStats(totalSpent: 12450, byCategory: {}, purchaseCount: 3);
    expect(budgetUsage(stats, const Budget(amount: 15000)), closeTo(0.83, 0.001));
    expect(budgetUsage(stats, const Budget()), isNull);
  });

  test('suggestedBudget averages the last 3 months with spending, to ৳100', () {
    final history = [
      MonthTotal(DateTime(2026, 6), 10200),
      MonthTotal(DateTime(2026, 7), 0),
      MonthTotal(DateTime(2026, 8), 9900),
      MonthTotal(DateTime(2026, 9), 12100),
      MonthTotal(DateTime(2026, 10), 11250),
      MonthTotal(DateTime(2026, 11), 500),
    ];
    // Before November: Aug, Sep, Oct → 11083 → 11100
    expect(suggestedBudget(history, DateTime(2026, 11)), 11100);
    expect(suggestedBudget(const [], DateTime(2026, 11)), isNull);
  });
}
