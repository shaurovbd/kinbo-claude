import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../../firebase/firebase_providers.dart';
import '../domain/app_user.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository(this._auth, this._db);

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  AppUser? _map(User? u) => u == null
      ? null
      : AppUser(
          uid: u.uid,
          displayName: (u.displayName?.trim().isNotEmpty ?? false) ? u.displayName!.trim() : (u.email ?? '').split('@').first,
          email: u.email ?? '',
          photoUrl: u.photoURL,
        );

  @override
  Stream<AppUser?> authStateChanges() => _auth.userChanges().map(_map);

  @override
  AppUser? get currentUser => _map(_auth.currentUser);

  Future<T> _guard<T>(Future<T> Function() body) async {
    try {
      return await body();
    } on FirebaseAuthException catch (e) {
      throw AuthFailure(e.code);
    }
  }

  Future<void> _ensureUserDoc(User u, {String? name}) {
    final displayName = name ?? u.displayName ?? (u.email ?? '').split('@').first;
    return _db.collection(Paths.users).doc(u.uid).set({
      'displayName': displayName,
      'email': u.email,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  @override
  Future<void> signInWithEmail(String email, String password) => _guard(() async {
        final cred = await _auth.signInWithEmailAndPassword(email: email.trim(), password: password);
        await _ensureUserDoc(cred.user!);
      });

  @override
  Future<void> registerWithEmail(String name, String email, String password) => _guard(() async {
        final cred = await _auth.createUserWithEmailAndPassword(email: email.trim(), password: password);
        await cred.user!.updateDisplayName(name.trim());
        await _ensureUserDoc(cred.user!, name: name.trim());
        await cred.user!.reload();
      });

  @override
  Future<void> signInWithGoogle() => _guard(() async {
        // Browser-based Google sign-in handled by Firebase itself; no extra
        // plugin needed. Requires the app's SHA-1 in Firebase project settings.
        final provider = GoogleAuthProvider()..setCustomParameters({'prompt': 'select_account'});
        final cred = await _auth.signInWithProvider(provider);
        await _ensureUserDoc(cred.user!);
      });

  @override
  Future<void> sendPasswordReset(String email) => _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<void> signOut() => _auth.signOut();

  @override
  Future<void> deleteAccount() => _guard(() async {
        final user = _auth.currentUser;
        if (user == null) return;
        // Firebase only deletes accounts that signed in recently. Check first,
        // so we never wipe data and then fail to delete the account.
        final lastSignIn = user.metadata.lastSignInTime;
        if (lastSignIn == null || DateTime.now().difference(lastSignIn) > const Duration(minutes: 5)) {
          throw const AuthFailure('requires-recent-login');
        }
        final uid = user.uid;

        // 1. Lists: delete solo lists, hand over owned shared lists, leave the rest.
        final lists = await _db.collection(Paths.lists).where('memberIds', arrayContains: uid).get();
        for (final doc in lists.docs) {
          final data = doc.data();
          final members = List<String>.from(data['memberIds'] as List? ?? const []);
          final others = members.where((m) => m != uid).toList();
          if (data['ownerId'] == uid && others.isEmpty) {
            await _deleteSubcollection(doc.reference.collection(Paths.products));
            await _deleteSubcollection(doc.reference.collection(Paths.activities));
            await doc.reference.delete();
          } else if (data['ownerId'] == uid) {
            final heir = others.first;
            await doc.reference.update({
              'ownerId': heir,
              'memberIds': FieldValue.arrayRemove([uid]),
              'roles.$heir': 'owner',
              'roles.$uid': FieldValue.delete(),
              'memberNames.$uid': FieldValue.delete(),
            });
          } else {
            await doc.reference.update({
              'memberIds': FieldValue.arrayRemove([uid]),
              'roles.$uid': FieldValue.delete(),
              'memberNames.$uid': FieldValue.delete(),
            });
          }
        }

        // 2. Personal expense records.
        await _deleteQuery(_db.collection(Paths.expenses).where('payerId', isEqualTo: uid));

        // 3. Personal sub-collections, then the user document.
        final userRef = _db.collection(Paths.users).doc(uid);
        for (final sub in [Paths.monthlyStats, 'budgets', 'categories']) {
          await _deleteSubcollection(userRef.collection(sub));
        }
        await userRef.delete();

        // 4. The account itself.
        await user.delete();
      });

  Future<void> _deleteSubcollection(CollectionReference<Map<String, dynamic>> col) => _deleteQuery(col);

  Future<void> _deleteQuery(Query<Map<String, dynamic>> query) async {
    while (true) {
      final snap = await query.limit(200).get();
      if (snap.docs.isEmpty) return;
      final batch = _db.batch();
      for (final d in snap.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
      if (snap.docs.length < 200) return;
    }
  }
}
