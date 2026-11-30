import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../firebase/firebase_providers.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../shopping_lists/domain/models.dart';
import '../data/firestore_insights_repository.dart';
import '../domain/insights_repository.dart';

final insightsRepositoryProvider = Provider<InsightsRepository>(
  (ref) => FirestoreInsightsRepository(ref.watch(firestoreProvider)),
);

DateTime _firstOfThisMonth() {
  final now = DateTime.now();
  return DateTime(now.year, now.month);
}

/// The month the Insights screen shows (first day of that month).
final selectedMonthProvider = StateProvider<DateTime>((ref) => _firstOfThisMonth());

final monthStatsProvider = StreamProvider.family<MonthlyStats, DateTime>((ref, month) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(insightsRepositoryProvider).watchStats(user.uid, month);
});

final budgetProvider = StreamProvider.family<Budget, DateTime>((ref, month) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(insightsRepositoryProvider).watchBudget(user.uid, month);
});

final expensesProvider = StreamProvider.family<List<Expense>, DateTime>((ref, month) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(insightsRepositoryProvider).watchExpenses(user.uid, month);
});

final historyProvider = StreamProvider.family<List<MonthTotal>, DateTime>((ref, last) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(insightsRepositoryProvider).watchHistory(user.uid, last);
});

/// Budget usage for a month: 0.83 = 83 %. Null without a budget.
double? budgetUsage(MonthlyStats stats, Budget budget) =>
    budget.isSet ? (stats.totalSpent / budget.amount!).toDouble() : null;

/// Average of the last three months that had spending, for the budget hint.
num? suggestedBudget(List<MonthTotal> history, DateTime month) {
  final past = history.where((m) => m.month.isBefore(month) && m.total > 0).toList();
  if (past.isEmpty) return null;
  final recent = past.length > 3 ? past.sublist(past.length - 3) : past;
  final avg = recent.fold<num>(0, (acc, m) => acc + m.total) / recent.length;
  return (avg / 100).round() * 100; // round to the nearest ৳100
}
