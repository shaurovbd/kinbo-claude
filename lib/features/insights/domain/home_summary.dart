import '../../shopping_lists/domain/models.dart';
import 'insights_repository.dart';

/// First day (Saturday, midnight) of the week [now] is in.
DateTime weekStart(DateTime now) {
  final daysSinceSaturday = (now.weekday - DateTime.saturday + 7) % 7;
  return DateTime(now.year, now.month, now.day - daysSinceSaturday);
}

/// What was spent on each day of the week [now] is in, Saturday first. A
/// purchase that has not reached the server has no time yet: it counts today.
List<num> weekTotals(Iterable<Expense> expenses, DateTime now) {
  final start = weekStart(now);
  final days = [for (var i = 0; i < 7; i++) DateTime(start.year, start.month, start.day + i)];
  final totals = List<num>.filled(7, 0);
  for (final e in expenses) {
    final at = e.purchasedAt ?? now;
    final index = days.indexOf(DateTime(at.year, at.month, at.day));
    if (index >= 0) totals[index] += e.amount;
  }
  return totals;
}

/// One part of the month's spending. [categoryId] null means everything else.
class SpendSlice {
  const SpendSlice(this.categoryId, this.amount);
  final String? categoryId;
  final num amount;
}

/// The [top] biggest categories, then the rest as one slice. Slices keep the
/// order of [order], so a category does not jump around as amounts change.
List<SpendSlice> spendSlices(MonthlyStats stats, {required List<String> order, int top = 3}) {
  final entries = stats.byCategory.entries.where((e) => e.value > 0).toList()
    ..sort((a, b) => b.value.compareTo(a.value));
  final shown = entries.where((e) => order.contains(e.key)).take(top).toList()
    ..sort((a, b) => order.indexOf(a.key).compareTo(order.indexOf(b.key)));
  final shownKeys = shown.map((e) => e.key).toSet();
  final rest = entries.where((e) => !shownKeys.contains(e.key)).fold<num>(0, (sum, e) => sum + e.value);
  return [
    for (final e in shown) SpendSlice(e.key, e.value),
    if (rest > 0) SpendSlice(null, rest),
  ];
}

/// Whole percentages of [amounts] that always add up to 100.
List<int> percentages(List<num> amounts) {
  final total = amounts.fold<num>(0, (sum, a) => sum + a);
  if (total <= 0) return List.filled(amounts.length, 0);
  final exact = [for (final a in amounts) a / total * 100];
  final result = [for (final e in exact) e.floor()];
  final byRemainder = List.generate(amounts.length, (i) => i)
    ..sort((a, b) => (exact[b] - result[b]).compareTo(exact[a] - result[a]));
  var missing = 100 - result.fold<int>(0, (sum, p) => sum + p);
  for (final i in byRemainder) {
    if (missing <= 0) break;
    result[i]++;
    missing--;
  }
  return result;
}
