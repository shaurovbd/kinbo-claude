import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/formatters.dart';
import '../../../firebase/firebase_providers.dart';
import '../../shopping_lists/domain/models.dart';
import '../domain/insights_repository.dart';
import '../../../core/utils/safe_parse.dart';

class FirestoreInsightsRepository implements InsightsRepository {
  FirestoreInsightsRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _user(String uid) => _db.collection(Paths.users).doc(uid);

  @override
  Stream<MonthlyStats> watchStats(String uid, DateTime month) => _user(uid)
      .collection(Paths.monthlyStats)
      .doc(monthKey(month))
      .snapshots()
      .map((d) => MonthlyStats.fromMap(d.data()));

  @override
  Stream<Budget> watchBudget(String uid, DateTime month) => _user(uid)
      .collection('budgets')
      .doc(monthKey(month))
      .snapshots()
      .map((d) => Budget(amount: numOrNull(d.data()?['amount'])));

  @override
  Future<void> setBudget(String uid, DateTime month, num? amount) {
    final ref = _user(uid).collection('budgets').doc(monthKey(month));
    if (amount == null || amount <= 0) return ref.delete();
    return ref.set({'amount': amount, 'updatedAt': FieldValue.serverTimestamp()});
  }

  @override
  Stream<List<Expense>> watchExpenses(String uid, DateTime month) => _db
      .collection(Paths.expenses)
      // Two equality filters need no composite index; sorted on the device.
      .where('payerId', isEqualTo: uid)
      .where('month', isEqualTo: monthKey(month))
      .snapshots()
      .map((s) {
    final list = s.docs.map(Expense.fromDoc).toList();
    list.sort((a, b) => (b.purchasedAt ?? DateTime(2100)).compareTo(a.purchasedAt ?? DateTime(2100)));
    return list;
  });

  @override
  Stream<List<Expense>> watchRecentPurchases(String uid, {int limit = 400}) => _db
      .collection(Paths.expenses)
      .where('payerId', isEqualTo: uid)
      // Newest first, so the limit drops the oldest (index: payerId, purchasedAt).
      .orderBy('purchasedAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(Expense.fromDoc).toList());

  @override
  Stream<List<MonthTotal>> watchHistory(String uid, DateTime last, {int count = 6}) {
    final months = [for (var i = count - 1; i >= 0; i--) DateTime(last.year, last.month - i)];
    final keys = months.map(monthKey).toList();
    return _user(uid)
        .collection(Paths.monthlyStats)
        .where(FieldPath.documentId, whereIn: keys)
        .snapshots()
        .map((s) {
      final totals = {for (final d in s.docs) d.id: MonthlyStats.fromMap(d.data()).totalSpent};
      return [for (final m in months) MonthTotal(m, totals[monthKey(m)] ?? 0)];
    });
  }
}
