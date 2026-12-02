import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../firebase/firebase_providers.dart';
import '../domain/item_memory.dart';

/// Reads what this person's items were last time. The writes happen inside
/// the list repository's batches (adding and buying), so they work offline
/// and cost no extra round trip.
class ItemMemoryRepository {
  ItemMemoryRepository(this._db);

  final FirebaseFirestore _db;

  static const limit = 300;

  static DocumentReference<Map<String, dynamic>> ref(FirebaseFirestore db, String uid, String key) =>
      db.collection(Paths.users).doc(uid).collection(Paths.itemMemory).doc(key);

  /// The most recently used items, by key.
  Stream<Map<String, RememberedItem>> watch(String uid) => _db
      .collection(Paths.users)
      .doc(uid)
      .collection(Paths.itemMemory)
      .orderBy('updatedAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => {for (final d in s.docs) d.id: RememberedItem.fromMap(d.data())});
}
