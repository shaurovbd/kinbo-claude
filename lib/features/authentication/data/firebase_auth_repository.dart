import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../firebase/firebase_providers.dart';
import '../../shopping_lists/data/firestore_list_repository.dart';
import '../domain/app_user.dart';
import '../../../core/utils/safe_parse.dart';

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
      if (u.photoURL != null) 'photoUrl': u.photoURL,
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

  /// Web OAuth client id from google-services.json, passed in at build time
  /// by CI (`--dart-define=GOOGLE_WEB_CLIENT_ID=...`). Not a secret.
  static const _webClientId = String.fromEnvironment('GOOGLE_WEB_CLIENT_ID');

  Future<void>? _googleInit;

  Future<void> _initGoogle() => _googleInit ??= GoogleSignIn.instance.initialize(
        serverClientId: _webClientId.isEmpty ? null : _webClientId,
      );

  @override
  Future<void> signInWithGoogle() => _guard(() async {
        // Native Android account picker (Credential Manager). The earlier
        // browser-redirect flow failed on phones where Chrome partitions
        // storage ("missing initial state").
        try {
          await _initGoogle();
          final account = await GoogleSignIn.instance.authenticate();
          final idToken = account.authentication.idToken;
          if (idToken == null) throw const AuthFailure('google-no-token');
          final cred = await _auth.signInWithCredential(GoogleAuthProvider.credential(idToken: idToken));
          final user = cred.user!;
          // An account first created with email/password keeps an empty
          // name and photo; fill them from the Google profile.
          // The account picker may not return a name; the Google profile
          // that Firebase received in the ID token usually has it.
          String? googleName = account.displayName?.trim();
          if (googleName == null || googleName.isEmpty) {
            for (final info in user.providerData) {
              if (info.providerId == 'google.com' && (info.displayName?.trim().isNotEmpty ?? false)) {
                googleName = info.displayName!.trim();
                break;
              }
            }
          }
          final current = user.displayName?.trim() ?? '';
          final emailPrefix = (user.email ?? '').split('@').first;
          if ((current.isEmpty || current == emailPrefix) && googleName != null && googleName.isNotEmpty) {
            await user.updateDisplayName(googleName);
          }
          if (user.photoURL == null && account.photoUrl != null) {
            await user.updatePhotoURL(account.photoUrl);
          }
          await user.reload();
          await _ensureUserDoc(_auth.currentUser ?? user, name: googleName);
        } on GoogleSignInException catch (e) {
          throw AuthFailure(e.code == GoogleSignInExceptionCode.canceled ? 'canceled' : 'google-${e.code.name}');
        }
      });

  @override
  Future<void> updateDisplayName(String name) => _guard(() async {
        final user = _auth.currentUser;
        if (user == null) return;
        await user.updateDisplayName(name.trim());
        await user.reload();
        await _ensureUserDoc(_auth.currentUser ?? user, name: name.trim());
      });

  @override
  Future<void> sendPasswordReset(String email) => _guard(() => _auth.sendPasswordResetEmail(email: email.trim()));

  @override
  Future<void> signOut() async {
    // Also forget the Google account, so the picker shows next time.
    try {
      await _initGoogle();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await _auth.signOut();
  }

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
        final userRef = _db.collection(Paths.users).doc(uid);

        // 0. Stop the app putting the profile photo back on lists while we
        // take it off them below.
        await userRef.set({'hidePhoto': true}, SetOptions(merge: true));

        // 1. Lists: delete solo lists, hand over owned shared lists, leave the rest.
        final lists = await _db.collection(Paths.lists).where('memberIds', arrayContains: uid).get();
        for (final doc in lists.docs) {
          final data = doc.data();
          final members = strList(data['memberIds']);
          final others = members.where((m) => m != uid).toList();
          if (data['ownerId'] == uid && others.isEmpty) {
            await _deleteSubcollection(doc.reference.collection(Paths.products));
            await _deleteQuery(doc.reference.collection(Paths.activities).where('memberIds', arrayContains: uid));
            await doc.reference.delete();
          } else if (data['ownerId'] == uid) {
            final heir = others.first;
            await doc.reference.update({
              'ownerId': heir,
              'memberIds': FieldValue.arrayRemove([uid]),
              'roles.$heir': 'owner',
              'roles.$uid': FieldValue.delete(),
              'memberNames.$uid': FieldValue.delete(),
              'memberPhotos.$uid': FieldValue.delete(),
            });
          } else {
            // The leave rule allows no other field, so the photo goes first.
            if (strMap(data['memberPhotos']).containsKey(uid)) {
              try {
                await doc.reference.update({'memberPhotos.$uid': FieldValue.delete()});
              } catch (_) {}
            }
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
        // 'catalog' holds private names for barcodes.
        for (final sub in [Paths.monthlyStats, Paths.itemMemory, 'budgets', 'categories', 'catalog']) {
          await _deleteSubcollection(userRef.collection(sub));
        }
        await userRef.delete();

        // 4. The account itself.
        await user.delete();
      });

  Future<void> _deleteSubcollection(CollectionReference<Map<String, dynamic>> col) => _deleteQuery(col);

  Future<void> _deleteQuery(Query<Map<String, dynamic>> query) async {
    while (true) {
      final snap = await query.limit(FirestoreListRepository.deletesPerBatch).get();
      if (snap.docs.isEmpty) return;
      final batch = _db.batch();
      for (final d in snap.docs) {
        batch.delete(d.reference);
      }
      await batch.commit();
      if (snap.docs.length < FirestoreListRepository.deletesPerBatch) return;
    }
  }
}
