import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../firebase/firebase_providers.dart';
import '../../shopping_lists/data/firestore_list_repository.dart';

/// The person's privacy choices and the data they can clear themselves.
/// Choices live on the user document, so every device follows them.
class PrivacyRepository {
  PrivacyRepository(this._db);

  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _user(String uid) => _db.collection(Paths.users).doc(uid);

  /// True when the person does not want their profile photo on shared lists.
  Stream<bool> watchHidePhoto(String uid) => _user(uid).snapshots().map((d) => d.data()?['hidePhoto'] == true);

  Future<void> setHidePhoto(String uid, bool hide) => _user(uid).set({'hidePhoto': hide}, SetOptions(merge: true));

  /// Forgets every remembered item (amounts, units, prices used for
  /// suggestions). Returns how many were removed.
  Future<int> clearItemMemory(String uid) async {
    final col = _user(uid).collection(Paths.itemMemory);
    var removed = 0;
    while (true) {
      final snap = await col.limit(FirestoreListRepository.deletesPerBatch).get();
      if (snap.docs.isEmpty) return removed;
      final batch = _db.batch();
      for (final d in snap.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
      removed += snap.docs.length;
      if (snap.docs.length < FirestoreListRepository.deletesPerBatch) return removed;
    }
  }
}

/// The photo to show on the person's lists: none when they chose to hide it,
/// and only https links (the rules accept nothing else).
String? wantedListPhoto(String? photoUrl, {required bool hide}) {
  if (hide || photoUrl == null) return null;
  return photoUrl.startsWith('https://') ? photoUrl : null;
}
