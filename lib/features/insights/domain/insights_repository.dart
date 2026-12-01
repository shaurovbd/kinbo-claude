import 'package:cloud_firestore/cloud_firestore.dart';

import '../../shopping_lists/domain/models.dart';

/// One bought item, as recorded for the buyer's expense history.
class Expense {
  const Expense({
    required this.id,
    required this.amount,
    required this.categoryId,
    required this.productName,
    required this.listName,
    required this.listId,
    this.purchasedAt,
  });

  final String id;
  final num amount;
  final String categoryId;
  final String productName;
  final String listName;
  final String listId;
  final DateTime? purchasedAt;

  factory Expense.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final ts = d['purchasedAt'];
    return Expense(
      id: doc.id,
      amount: d['amount'] is num ? d['amount'] as num : 0,
      categoryId: d['categoryId'] as String? ?? 'other',
      productName: d['productName'] as String? ?? '',
      listName: d['listName'] as String? ?? '',
      listId: d['listId'] as String? ?? '',
      purchasedAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}

/// A month's budget. [amount] is null when none is set.
class Budget {
  const Budget({this.amount});
  final num? amount;
  bool get isSet => amount != null && amount! > 0;
}

/// Monthly totals for the chart, oldest first.
class MonthTotal {
  const MonthTotal(this.month, this.total);
  final DateTime month;
  final num total;
}

abstract interface class InsightsRepository {
  Stream<MonthlyStats> watchStats(String uid, DateTime month);
  Stream<Budget> watchBudget(String uid, DateTime month);
  Future<void> setBudget(String uid, DateTime month, num? amount);

  /// The user's purchases in [month], newest first.
  Stream<List<Expense>> watchExpenses(String uid, DateTime month);

  /// The user's most recent purchases across all months (for suggestions).
  Stream<List<Expense>> watchRecentPurchases(String uid, {int limit = 400});

  /// Totals for the [count] months ending with [last], oldest first
  /// (months without spending are 0).
  Stream<List<MonthTotal>> watchHistory(String uid, DateTime last, {int count = 6});
}
