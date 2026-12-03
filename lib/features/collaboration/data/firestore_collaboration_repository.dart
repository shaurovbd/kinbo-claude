import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';


import '../../../firebase/firebase_providers.dart';
import '../../authentication/domain/app_user.dart';
import '../../shopping_lists/domain/models.dart';
import '../domain/collaboration_repository.dart';
import '../../../core/utils/safe_parse.dart';

class FirestoreCollaborationRepository implements CollaborationRepository {
  FirestoreCollaborationRepository(this._db);

  final FirebaseFirestore _db;

  // No 0/O, 1/I/L: codes are read aloud and typed on phones.
  static const _alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const _validFor = Duration(days: 7);

  DocumentReference<Map<String, dynamic>> _list(String id) => _db.collection(Paths.lists).doc(id);

  static String normalize(String raw) => raw.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  String _newCode() {
    final random = Random.secure();
    return List.generate(8, (_) => _alphabet[random.nextInt(_alphabet.length)]).join();
  }

  @override
  Future<Invite> createInvite(ShoppingList list, ListRole role, AppUser user) async {
    final code = _newCode();
    final expiresAt = DateTime.now().add(_validFor);
    await _db.collection(Paths.invites).doc(code).set({
      'listId': list.id,
      'listName': list.name,
      'role': role.name,
      'epoch': list.inviteEpoch,
      'createdBy': user.uid,
      'fromName': user.displayName.length > 80 ? user.displayName.substring(0, 80) : user.displayName,
      'createdAt': FieldValue.serverTimestamp(),
      'expiresAt': Timestamp.fromDate(expiresAt),
    });
    return Invite(code: code, listId: list.id, role: role, expiresAt: expiresAt);
  }

  /// Reads the invite from the server. An invite link often cold-starts the
  /// app, and Firestore's first connection attempt can fail before it is up;
  /// a server read then fails at once with 'unavailable'. So wait and retry a
  /// few times before giving up.
  Future<DocumentSnapshot<Map<String, dynamic>>> _fetchInvite(String code) async {
    const delays = [Duration(seconds: 1), Duration(seconds: 2), Duration(seconds: 3), Duration(seconds: 4)];
    for (var attempt = 0;; attempt++) {
      try {
        return await _db
            .collection(Paths.invites)
            .doc(code)
            .get(const GetOptions(source: Source.server))
            .timeout(const Duration(seconds: 15));
      } on TimeoutException {
        if (attempt >= delays.length) {
          throw FirebaseException(plugin: 'cloud_firestore', code: 'unavailable', message: 'Invite read timed out');
        }
      } on FirebaseException catch (e) {
        if (e.code != 'unavailable') throw const CollaborationFailure('invite-invalid');
        if (attempt >= delays.length) rethrow;
      }
      await Future<void>.delayed(delays[attempt]);
    }
  }

  @override
  Future<InvitePreview> previewInvite(String rawCode) async {
    final code = normalize(rawCode);
    if (code.length != 8) throw const CollaborationFailure('invite-invalid');
    final invite = await _fetchInvite(code);
    final data = invite.data();
    final listId = data == null ? '' : str(data['listId']);
    if (!invite.exists || data == null || listId.isEmpty) throw const CollaborationFailure('invite-invalid');
    final expiresAt = dateOrNull(data['expiresAt']);
    if (expiresAt == null || expiresAt.isBefore(DateTime.now())) throw const CollaborationFailure('invite-expired');
    return InvitePreview(
      code: code,
      listId: listId,
      listName: str(data['listName'], ''),
      role: data['role'] == 'viewer' ? ListRole.viewer : ListRole.editor,
      fromName: strOrNull(data['fromName']),
    );
  }

  @override
  Future<String> joinWithCode(String rawCode, AppUser user) async {
    final code = normalize(rawCode);
    if (code.length != 8) throw const CollaborationFailure('invite-invalid');

    final invite = await _fetchInvite(code);
    final data = invite.data();
    if (!invite.exists || data == null) throw const CollaborationFailure('invite-invalid');

    final listId = str(data['listId']);
    if (listId.isEmpty) throw const CollaborationFailure('invite-invalid');
    final expiresAt = dateOrNull(data['expiresAt']);
    if (expiresAt == null || expiresAt.isBefore(DateTime.now())) {
      throw const CollaborationFailure('invite-expired');
    }
    final role = data['role'] == 'viewer' ? 'viewer' : 'editor';

    try {
      // The code goes into the joiner's own joins/{uid} document (readable only
      // by them); the rules check it together with the membership change.
      final batch = _db.batch();
      batch.set(_list(listId).collection('joins').doc(user.uid), {
        'code': code,
        'joinedAt': FieldValue.serverTimestamp(),
      });
      batch.update(_list(listId), {
        'memberIds': FieldValue.arrayUnion([user.uid]),
        'roles.${user.uid}': role,
        'memberNames.${user.uid}': user.displayName,
      });
      await batch.commit();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        // Either already a member (then we can read the list) or the list is gone.
        try {
          final snap = await _list(listId).get();
          if (snap.exists) throw CollaborationFailure('already-member', listId: listId);
        } on FirebaseException {
          // Not readable: not a member, so the invite no longer works.
        }
        throw const CollaborationFailure('invite-invalid');
      }
      rethrow;
    }

    // Now a member: note it in the list's activity (best effort).
    try {
      final list = ShoppingList.fromDoc(await _list(listId).get());
      await _list(listId).collection(Paths.activities).add({
        'type': 'joined',
        'actorId': user.uid,
        'actorName': user.displayName,
        'productName': '',
        'listId': listId,
        'listName': list.name,
        'memberIds': list.memberIds,
        'createdAt': FieldValue.serverTimestamp(),
        'expireAt': Timestamp.fromDate(DateTime.now().add(const Duration(days: 90))),
      });
    } catch (_) {}
    return listId;
  }

  @override
  Future<void> setRole(ShoppingList list, String memberId, ListRole role) =>
      _list(list.id).update({'roles.$memberId': role.name});

  @override
  Future<void> removeMember(ShoppingList list, String memberId) => _list(list.id).update({
        'memberIds': FieldValue.arrayRemove([memberId]),
        'roles.$memberId': FieldValue.delete(),
        'memberNames.$memberId': FieldValue.delete(),
        'memberPhotos.$memberId': FieldValue.delete(),
        'inviteEpoch': FieldValue.increment(1),
      });

  @override
  Future<void> revokeInvites(ShoppingList list) => _list(list.id).update({'inviteEpoch': FieldValue.increment(1)});

  @override
  Future<void> removeLegacyJoinCode(ShoppingList list) => _list(list.id).update({'joinCode': FieldValue.delete()});

  @override
  Future<void> leave(ShoppingList list, AppUser user) async {
    // The photo first, on its own: older rules do not allow it in the leave.
    if (list.memberPhotos.containsKey(user.uid)) {
      try {
        await _list(list.id).update({'memberPhotos.${user.uid}': FieldValue.delete()});
      } catch (_) {}
    }
    await _list(list.id).update({
      'memberIds': FieldValue.arrayRemove([user.uid]),
      'roles.${user.uid}': FieldValue.delete(),
      'memberNames.${user.uid}': FieldValue.delete(),
    });
  }
}
