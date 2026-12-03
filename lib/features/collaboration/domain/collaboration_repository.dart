import '../../authentication/domain/app_user.dart';
import '../../shopping_lists/domain/models.dart';

/// An invite code for one list. Codes are 8 characters, valid for 7 days.
class Invite {
  const Invite({required this.code, required this.listId, required this.role, required this.expiresAt});
  final String code;
  final String listId;
  final ListRole role;
  final DateTime expiresAt;
}

/// What an invite link shows before joining.
class InvitePreview {
  const InvitePreview({required this.code, required this.listId, required this.listName, required this.role, this.fromName});
  final String code;
  final String listId;
  final String listName;
  final ListRole role;

  /// Who made the invite (newer invites only).
  final String? fromName;
}

/// Sharing a list: invite codes, joining, roles, removing and leaving.
///
/// On the Spark plan there is no server code: every change here is a single
/// write that the security rules check (owner-only actions, and joining only
/// with a valid, unexpired code for that list).
abstract interface class CollaborationRepository {
  /// Owner only. Creates a fresh code for [role] (editor or viewer).
  Future<Invite> createInvite(ShoppingList list, ListRole role, AppUser user);

  /// The list behind [code], without joining. Throws [CollaborationFailure]
  /// with `invite-invalid` or `invite-expired`.
  Future<InvitePreview> previewInvite(String code);

  /// Joins the list behind [code] and returns its id. Throws
  /// [CollaborationFailure] with `invite-invalid`, `invite-expired` or
  /// `already-member`.
  Future<String> joinWithCode(String code, AppUser user);

  /// Owner only.
  Future<void> setRole(ShoppingList list, String memberId, ListRole role);

  /// Owner only. Removes someone else from the list and invalidates every
  /// invite code, so the removed person cannot rejoin with an old one.
  Future<void> removeMember(ShoppingList list, String memberId);

  /// Owner only. Every invite code made so far stops working.
  Future<void> revokeInvites(ShoppingList list);

  /// Owner only. Removes the old `joinCode` field that earlier versions
  /// stored on the list (members could read it).
  Future<void> removeLegacyJoinCode(ShoppingList list);

  /// Editors and viewers leave a list they were invited to.
  Future<void> leave(ShoppingList list, AppUser user);
}

class CollaborationFailure implements Exception {
  const CollaborationFailure(this.code, {this.listId});
  final String code;
  final String? listId;

  @override
  String toString() => 'CollaborationFailure($code)';
}
