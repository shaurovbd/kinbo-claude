import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../collaboration/presentation/members_screen.dart' show collaborationRepositoryProvider;
import '../domain/models.dart';
import 'list_providers.dart';
import 'new_list_sheet.dart';

/// Card used on Home and My lists.
class ShoppingListCard extends ConsumerWidget {
  const ShoppingListCard({super.key, required this.list});

  final ShoppingList list;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final names = list.memberIds.map((id) => list.memberNames[id] ?? '?').toList();
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('/lists/${list.id}'),
        onLongPress: () => showListActions(context, ref, list),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                child: Text(list.name, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600), maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
              if (list.hasPendingWrites) Icon(Icons.cloud_upload_outlined, size: 18, color: scheme.onSurfaceVariant, semanticLabel: s.offlineSaved),
              Container(
                margin: const EdgeInsets.only(left: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                decoration: list.isShared ? BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(10)) : null,
                child: Text(list.isShared ? s.shared : s.onlyMe, style: theme.textTheme.labelSmall?.copyWith(color: list.isShared ? scheme.onSecondaryContainer : scheme.onSurfaceVariant)),
              ),
              IconButton(
                tooltip: s.rename,
                icon: const Icon(Icons.more_vert),
                onPressed: () => showListActions(context, ref, list),
              ),
            ]),
            Padding(
              padding: const EdgeInsets.only(right: 8, top: 4, bottom: 10),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(3),
                child: LinearProgressIndicator(value: list.progress, minHeight: 6, backgroundColor: scheme.outlineVariant),
              ),
            ),
            Row(children: [
              Expanded(
                child: Text(
                  '${s.progress(formatNumber(list.purchasedCount, bengaliDigits: bn), formatNumber(list.itemCount, bengaliDigits: bn))} · '
                  '${s.estimated(formatTaka(list.estimatedTotal, bengaliDigits: bn))} · '
                  '${s.listSpent(list.isShared, formatTaka(list.actualTotal, bengaliDigits: bn))}',
                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                ),
              ),
              for (final n in names.take(3))
                Padding(padding: const EdgeInsets.only(left: 2), child: InitialAvatar(name: n, size: 24)),
              const SizedBox(width: 8),
            ]),
          ]),
        ),
      ),
    );
  }
}

/// Offers an empty list or a ready-made one, then creates it. Returns the
/// new id, or null.
Future<String?> createListFlow(BuildContext context, WidgetRef ref) async {
  final s = ref.read(stringsProvider);
  final user = ref.read(currentUserProvider);
  if (user == null) return null;
  final choice = await showNewListSheet(context);
  if (choice == null || !context.mounted) return null;
  final messenger = ScaffoldMessenger.maybeOf(context);
  Future<void> failed(Object _) async {
    messenger?.showSnackBar(SnackBar(content: Text(s.somethingWrong)));
  }

  if (choice is TemplateChoice) {
    return ref.read(listRepositoryProvider).createListWithItems(choice.name, choice.items, user, onError: failed);
  }
  final name = await askText(context,
      title: s.newList, label: s.listName, hint: s.listNameHint, confirmLabel: s.create, cancelLabel: s.cancel);
  if (name == null || !context.mounted) return null;
  return ref.read(listRepositoryProvider).createList(name, user, onError: failed);
}

/// Bottom sheet with rename / duplicate / archive / delete.
Future<void> showListActions(BuildContext context, WidgetRef ref, ShoppingList list) async {
  final s = ref.read(stringsProvider);
  final user = ref.read(currentUserProvider);
  if (user == null) return;
  final repo = ref.read(listRepositoryProvider);
  final isOwner = list.ownerId == user.uid;
  final canEdit = list.canEdit(user.uid);
  // A shared list is archived for everyone only by its owner; the others
  // hide it for themselves, or leave.
  final canArchive = isOwner || (canEdit && !list.isShared);
  final canHide = !isOwner && list.isShared;
  final hiddenByMe = ref.read(hiddenListsProvider).valueOrNull?.contains(list.id) ?? false;

  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (canEdit) ListTile(leading: const Icon(Icons.edit_outlined), title: Text(s.rename), onTap: () => Navigator.pop(ctx, 'rename')),
        ListTile(leading: const Icon(Icons.copy_outlined), title: Text(s.duplicate), onTap: () => Navigator.pop(ctx, 'duplicate')),
        if (canArchive)
          ListTile(
            leading: Icon(list.archived ? Icons.unarchive_outlined : Icons.archive_outlined),
            title: Text(list.archived ? s.unarchive : s.archive),
            onTap: () => Navigator.pop(ctx, 'archive'),
          ),
        if (canHide || hiddenByMe)
          ListTile(
            leading: Icon(hiddenByMe ? Icons.visibility_outlined : Icons.visibility_off_outlined),
            title: Text(hiddenByMe ? s.showForMe : s.hideForMe),
            subtitle: hiddenByMe ? null : Text(s.hideForMeHelp),
            onTap: () => Navigator.pop(ctx, 'hide'),
          ),
        if (!isOwner)
          ListTile(
            leading: Icon(Icons.logout, color: Theme.of(ctx).colorScheme.error),
            title: Text(s.leaveList, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
            onTap: () => Navigator.pop(ctx, 'leave'),
          ),
        if (isOwner)
          ListTile(
            leading: Icon(Icons.delete_outline, color: Theme.of(ctx).colorScheme.error),
            title: Text(s.deleteList, style: TextStyle(color: Theme.of(ctx).colorScheme.error)),
            onTap: () => Navigator.pop(ctx, 'delete'),
          ),
      ]),
    ),
  );
  if (action == null || !context.mounted) return;

  switch (action) {
    case 'rename':
      final name = await askText(context,
          title: s.rename, label: s.listName, initial: list.name, confirmLabel: s.save, cancelLabel: s.cancel);
      if (name != null && context.mounted) fireAndReport(context, repo.renameList(list, name, user), s.somethingWrong);
    case 'duplicate':
      try {
        final id = await repo.duplicateList(list, s.copyOf(list.name), user);
        if (context.mounted) context.push('/lists/$id');
      } catch (e) {
        if (context.mounted) showMessage(context, withErrorCode(s.somethingWrong, e));
      }
    case 'archive':
      fireAndReport(context, repo.setArchived(list, !list.archived, user), s.somethingWrong);
    case 'hide':
      final hide = !hiddenByMe;
      fireAndReport(context, repo.setHiddenForMe(list.id, user.uid, hide), s.somethingWrong);
      if (hide) {
        showMessage(context, s.hiddenForMe);
        final router = GoRouter.of(context);
        if (router.canPop() && GoRouterState.of(context).uri.path.startsWith('/lists/')) router.pop();
      }
    case 'leave':
      final ok = await confirm(context,
          title: s.leaveList, body: s.leaveListConfirm(list.name), confirmLabel: s.leave, cancelLabel: s.cancel, destructive: true);
      if (!ok || !context.mounted) return;
      final router = GoRouter.of(context);
      try {
        await ref.read(collaborationRepositoryProvider).leave(list, user);
        if (router.canPop()) router.pop();
      } catch (e) {
        if (context.mounted) showMessage(context, withErrorCode(s.somethingWrong, e));
      }
    case 'delete':
      final ok = await confirm(context,
          title: s.deleteList, body: s.deleteListConfirm(list.name), confirmLabel: s.delete, cancelLabel: s.cancel, destructive: true);
      if (!ok || !context.mounted) return;
      final router = GoRouter.of(context);
      try {
        await repo.deleteList(list);
        if (router.canPop()) router.pop();
      } catch (e) {
        if (context.mounted) showMessage(context, withErrorCode(s.somethingWrong, e));
      }
  }
}
