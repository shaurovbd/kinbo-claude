import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../../firebase/firebase_providers.dart';
import '../../authentication/domain/app_user.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../shopping_lists/domain/models.dart';
import '../../shopping_lists/presentation/list_providers.dart';
import '../data/firestore_collaboration_repository.dart';
import '../domain/collaboration_repository.dart';

final collaborationRepositoryProvider = Provider<CollaborationRepository>(
  (ref) => FirestoreCollaborationRepository(ref.watch(firestoreProvider)),
);

String roleLabel(AppStrings s, ListRole? role) => switch (role) {
      ListRole.owner => s.roleOwner,
      ListRole.editor => s.roleEditor,
      ListRole.viewer => s.roleViewer,
      null => '',
    };

/// Members of one list: roles, invite, remove, leave.
class MembersScreen extends ConsumerWidget {
  const MembersScreen({super.key, required this.listId});
  final String listId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final user = ref.watch(currentUserProvider);
    final listAsync = ref.watch(listProvider(listId));
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(s.members)),
      body: listAsync.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: s.somethingWrong, error: e),
        data: (list) {
          if (list == null || user == null) return EmptyState(icon: Icons.group_off_outlined, title: s.somethingWrong);
          final isOwner = list.ownerId == user.uid;
          final ids = [...list.memberIds]..sort((a, b) {
              // Owner first, then by name.
              if (a == list.ownerId) return -1;
              if (b == list.ownerId) return 1;
              return (list.memberNames[a] ?? '').compareTo(list.memberNames[b] ?? '');
            });
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Text(list.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(s.membersCount(formatNumber(ids.length, bengaliDigits: ref.watch(bnDigitsProvider))), style: theme.textTheme.bodySmall),
            const SizedBox(height: 12),
            if (isOwner) ...[
              _LegacyCodeCleanup(list: list),
              FilledButton.icon(
                onPressed: () => _invite(context, ref, list, user),
                icon: const Icon(Icons.person_add_alt_1),
                label: Text(s.inviteMember),
              ),
              TextButton.icon(
                onPressed: () async {
                  final ok = await confirm(context,
                      title: s.revokeInvites, body: s.revokeInvitesConfirm, confirmLabel: s.revoke, cancelLabel: s.cancel, destructive: true);
                  if (!ok || !context.mounted) return;
                  try {
                    await ref.read(collaborationRepositoryProvider).revokeInvites(list);
                    if (context.mounted) showMessage(context, s.invitesRevoked);
                  } catch (e) {
                    if (context.mounted) showMessage(context, withErrorCode(s.somethingWrong, e));
                  }
                },
                icon: const Icon(Icons.link_off),
                label: Text(s.revokeInvites),
              ),
              const SizedBox(height: 8),
            ],
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                for (final id in ids) ...[
                  _MemberTile(list: list, memberId: id, me: user, isOwner: isOwner),
                  if (id != ids.last) const Divider(height: 1),
                ],
              ]),
            ),
            if (!isOwner) ...[
              const SizedBox(height: 20),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: theme.colorScheme.error),
                onPressed: () async {
                  final ok = await confirm(context,
                      title: s.leaveList, body: s.leaveListConfirm(list.name), confirmLabel: s.leave, cancelLabel: s.cancel, destructive: true);
                  if (!ok || !context.mounted) return;
                  final router = GoRouter.of(context);
                  try {
                    await ref.read(collaborationRepositoryProvider).leave(list, user);
                    router.go('/lists');
                  } catch (e) {
                    if (context.mounted) showMessage(context, withErrorCode(s.somethingWrong, e));
                  }
                },
                icon: const Icon(Icons.logout),
                label: Text(s.leaveList),
              ),
            ],
          ]);
        },
      ),
    );
  }

  Future<void> _invite(BuildContext context, WidgetRef ref, ShoppingList list, AppUser user) async {
    final s = ref.read(stringsProvider);
    final role = await showModalBottomSheet<ListRole>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(s.inviteAs, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const Icon(Icons.edit_note),
            title: Text(s.roleEditor),
            subtitle: Text(s.roleEditorHelp),
            onTap: () => Navigator.pop(ctx, ListRole.editor),
          ),
          ListTile(
            leading: const Icon(Icons.visibility_outlined),
            title: Text(s.roleViewer),
            subtitle: Text(s.roleViewerHelp),
            onTap: () => Navigator.pop(ctx, ListRole.viewer),
          ),
        ]),
      ),
    );
    if (role == null || !context.mounted) return;
    try {
      final invite = await ref.read(collaborationRepositoryProvider).createInvite(list, role, user);
      if (context.mounted) await showInviteCode(context, ref, list, invite);
    } catch (e) {
      if (context.mounted) showMessage(context, withErrorCode(s.inviteNeedsInternet, e));
    }
  }
}

/// Shows the new code big, with copy buttons for the code and a ready message.
Future<void> showInviteCode(BuildContext context, WidgetRef ref, ShoppingList list, Invite invite) {
  final s = ref.read(stringsProvider);
  final lang = ref.read(settingsProvider).languageCode;
  final until = DateFormat('d MMMM', lang).format(invite.expiresAt);
  final spaced = '${invite.code.substring(0, 4)} ${invite.code.substring(4)}';
  final message = s.inviteMessage(list.name, spaced);
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(s.inviteCode),
      content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 16),
          decoration: BoxDecoration(color: AppColors.brandSoft, borderRadius: BorderRadius.circular(14)),
          child: SelectableText(
            spaced,
            textAlign: TextAlign.center,
            style: const TextStyle(fontFamily: 'monospace', fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: 3, color: AppColors.onBrand),
          ),
        ),
        const SizedBox(height: 10),
        Text('${roleLabel(s, invite.role)} · ${s.validUntil(until)}', textAlign: TextAlign.center),
        const SizedBox(height: 6),
        Text(s.inviteHow, textAlign: TextAlign.center, style: Theme.of(ctx).textTheme.bodySmall),
      ]),
      actions: [
        TextButton(
          onPressed: () {
            Clipboard.setData(ClipboardData(text: invite.code));
            showMessage(context, s.copied);
          },
          child: Text(s.copyCode),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 44)),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: message));
            Navigator.pop(ctx);
            showMessage(context, s.messageCopied);
          },
          child: Text(s.copyMessage),
        ),
      ],
    ),
  );
}

/// Removes the readable `joinCode` left on lists by earlier versions, once,
/// when the owner opens the members screen.
class _LegacyCodeCleanup extends ConsumerStatefulWidget {
  const _LegacyCodeCleanup({required this.list});
  final ShoppingList list;

  @override
  ConsumerState<_LegacyCodeCleanup> createState() => _LegacyCodeCleanupState();
}

class _LegacyCodeCleanupState extends ConsumerState<_LegacyCodeCleanup> {
  @override
  void initState() {
    super.initState();
    if (widget.list.hasLegacyJoinCode) {
      ref.read(collaborationRepositoryProvider).removeLegacyJoinCode(widget.list).catchError((Object _) {});
    }
  }

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

class _MemberTile extends ConsumerWidget {
  const _MemberTile({required this.list, required this.memberId, required this.me, required this.isOwner});

  final ShoppingList list;
  final String memberId;
  final AppUser me;
  final bool isOwner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final name = list.memberNames[memberId] ?? '?';
    final role = list.roleOf(memberId);
    final isMe = memberId == me.uid;
    final canManage = isOwner && !isMe && role != ListRole.owner;
    final repo = ref.read(collaborationRepositoryProvider);

    return ListTile(
      leading: InitialAvatar(name: name, photoUrl: isMe ? me.photoUrl : list.photoOf(memberId)),
      title: Text(isMe ? '$name (${s.you})' : name),
      subtitle: Text(roleLabel(s, role)),
      trailing: canManage
          ? PopupMenuButton<String>(
              tooltip: s.manageMember,
              onSelected: (action) async {
                try {
                  switch (action) {
                    case 'editor':
                      await repo.setRole(list, memberId, ListRole.editor);
                    case 'viewer':
                      await repo.setRole(list, memberId, ListRole.viewer);
                    case 'remove':
                      final ok = await confirm(context,
                          title: s.removeMember,
                          body: s.removeMemberConfirm(name),
                          confirmLabel: s.removeMember,
                          cancelLabel: s.cancel,
                          destructive: true);
                      if (ok) await repo.removeMember(list, memberId);
                  }
                } catch (e) {
                  if (context.mounted) showMessage(context, withErrorCode(s.somethingWrong, e));
                }
              },
              itemBuilder: (_) => [
                if (role != ListRole.editor) PopupMenuItem(value: 'editor', child: Text(s.makeEditor)),
                if (role != ListRole.viewer) PopupMenuItem(value: 'viewer', child: Text(s.makeViewer)),
                PopupMenuItem(value: 'remove', child: Text(s.removeMember, style: TextStyle(color: Theme.of(context).colorScheme.error))),
              ],
            )
          : null,
    );
  }
}

/// "Got an invite code?" card, used on the Activity and My lists screens.
class JoinWithCodeCard extends ConsumerStatefulWidget {
  const JoinWithCodeCard({super.key});

  @override
  ConsumerState<JoinWithCodeCard> createState() => _JoinWithCodeCardState();
}

class _JoinWithCodeCardState extends ConsumerState<JoinWithCodeCard> {
  final _controller = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _join() async {
    final s = ref.read(stringsProvider);
    final user = ref.read(currentUserProvider);
    if (user == null || _controller.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final listId = await ref.read(collaborationRepositoryProvider).joinWithCode(_controller.text, user);
      _controller.clear();
      if (mounted) {
        showMessage(context, s.joined);
        context.push('/lists/$listId');
      }
    } on CollaborationFailure catch (e) {
      if (!mounted) return;
      if (e.code == 'already-member' && e.listId != null) {
        context.push('/lists/${e.listId}');
      } else {
        showMessage(context, e.code == 'invite-expired' ? s.inviteExpired : s.inviteInvalid);
      }
    } catch (e) {
      if (mounted) showMessage(context, withErrorCode(s.inviteNeedsInternet, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: Theme.of(context).colorScheme.secondaryContainer, borderRadius: BorderRadius.circular(18)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(s.haveInviteCode,
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15, color: Theme.of(context).colorScheme.onSecondaryContainer)),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _controller,
              textCapitalization: TextCapitalization.characters,
              autocorrect: false,
              onSubmitted: (_) => _join(),
              decoration: InputDecoration(hintText: 'K7P2 QX9M', labelText: s.inviteCode),
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 52),
              backgroundColor: AppColors.onBrand,
              foregroundColor: Colors.white,
            ),
            onPressed: _busy ? null : _join,
            child: _busy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : Text(s.join),
          ),
        ]),
      ]),
    );
  }
}
