import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../shopping_lists/presentation/list_providers.dart';
import '../domain/collaboration_repository.dart';
import 'members_screen.dart';

/// Opened by an invite link: shows which list it is and joins in one tap.
class JoinInviteScreen extends ConsumerStatefulWidget {
  const JoinInviteScreen({super.key, required this.code});

  final String code;

  @override
  ConsumerState<JoinInviteScreen> createState() => _JoinInviteScreenState();
}

class _JoinInviteScreenState extends ConsumerState<JoinInviteScreen> {
  late Future<InvitePreview> _preview;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _preview = ref.read(collaborationRepositoryProvider).previewInvite(widget.code);
  }

  void _reload() => setState(() {
        _preview = ref.read(collaborationRepositoryProvider).previewInvite(widget.code);
      });

  void _home() => context.go('/home');

  void _openList(String listId) {
    final router = GoRouter.of(context);
    router.go('/home');
    router.push('/lists/$listId');
  }

  Future<void> _join() async {
    final s = ref.read(stringsProvider);
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    setState(() => _busy = true);
    try {
      final listId = await ref.read(collaborationRepositoryProvider).joinWithCode(widget.code, user);
      if (!mounted) return;
      showMessage(context, s.joined);
      _openList(listId);
    } on CollaborationFailure catch (e) {
      if (!mounted) return;
      if (e.code == 'already-member' && e.listId != null) {
        _openList(e.listId!);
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
    final theme = Theme.of(context);
    final myLists = ref.watch(myListsProvider).valueOrNull ?? const [];
    return Scaffold(
      appBar: AppBar(leading: IconButton(icon: const Icon(Icons.close), tooltip: s.notNow, onPressed: _home)),
      body: FutureBuilder<InvitePreview>(
        future: _preview,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) return const LoadingView();
          final error = snap.error;
          if (error != null || snap.data == null) {
            final text = error is CollaborationFailure
                ? (error.code == 'invite-expired' ? s.inviteExpired : s.inviteInvalid)
                : withErrorCode(s.inviteNeedsInternet, error ?? '');
            return EmptyState(
              icon: Icons.link_off,
              title: text,
              // A network problem can pass; an invalid or expired code cannot.
              action: error is CollaborationFailure
                  ? null
                  : FilledButton.icon(
                      onPressed: _reload,
                      icon: const Icon(Icons.refresh),
                      label: Text(s.retry),
                    ),
            );
          }
          final invite = snap.data!;
          final member = myLists.any((l) => l.id == invite.listId);
          final from = invite.fromName?.trim() ?? '';
          return SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                const Spacer(),
                Image.asset('assets/splash/bag.webp', height: 120, semanticLabel: 'Kinbo'),
                const SizedBox(height: 24),
                Text(
                  from.isEmpty ? s.inviteTo(invite.listName) : s.inviteFrom(from, invite.listName),
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700, height: 1.35),
                ),
                const SizedBox(height: 8),
                Text(
                  member ? s.alreadyInList : '${roleLabel(s, invite.role)} · ${invite.role.name == 'viewer' ? s.roleViewerHelp : s.roleEditorHelp}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
                const Spacer(),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                  onPressed: _busy ? null : (member ? () => _openList(invite.listId) : _join),
                  child: _busy
                      ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(member ? s.openList : s.joinThisList),
                ),
                const SizedBox(height: 8),
                TextButton(onPressed: _home, child: Text(s.notNow)),
              ]),
            ),
          );
        },
      ),
    );
  }
}
