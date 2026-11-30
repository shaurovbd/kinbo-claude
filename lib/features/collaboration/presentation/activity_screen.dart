import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/state_views.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../shopping_lists/domain/models.dart';
import '../../shopping_lists/presentation/list_providers.dart';
import 'members_screen.dart';

/// Recent activity across all of the user's lists, grouped by day.
class ActivityScreen extends ConsumerWidget {
  const ActivityScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final activities = ref.watch(activitiesProvider);
    return Scaffold(
      appBar: AppBar(title: Text(s.navActivity)),
      body: activities.when(
        loading: () => const LoadingView(),
        error: (e, _) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
          const JoinWithCodeCard(),
          ErrorView(message: s.somethingWrong, error: e, retryLabel: s.retry, onRetry: () => ref.invalidate(activitiesProvider)),
        ]),
        data: (items) {
          if (items.isEmpty) {
            return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
              const JoinWithCodeCard(),
              const SizedBox(height: 32),
              EmptyState(icon: Icons.history, title: s.activityEmpty),
            ]);
          }
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          String group(Activity a) {
            final t = a.createdAt ?? now;
            final day = DateTime(t.year, t.month, t.day);
            if (day == today) return s.today;
            if (day == today.subtract(const Duration(days: 1))) return s.yesterday;
            return s.earlier;
          }

          final children = <Widget>[const JoinWithCodeCard(), const SizedBox(height: 4)];
          String? current;
          for (final a in items) {
            final g = group(a);
            if (g != current) {
              current = g;
              children.add(Padding(
                padding: const EdgeInsets.only(top: 12, bottom: 6),
                child: Text(g, style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
              ));
            }
            children.add(_ActivityTile(activity: a));
          }
          return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 24), children: children);
        },
      ),
    );
  }
}

class _ActivityTile extends ConsumerWidget {
  const _ActivityTile({required this.activity});
  final Activity activity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final lang = ref.watch(settingsProvider).languageCode;
    final bn = ref.watch(bnDigitsProvider);
    final me = ref.watch(currentUserProvider);
    final theme = Theme.of(context);
    final who = activity.actorId == me?.uid ? (lang == 'bn' ? 'আপনি' : 'You') : activity.actorName;
    final time = activity.createdAt == null ? '' : DateFormat('h:mm a', lang).format(activity.createdAt!);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () => context.push('/lists/${activity.listId}'),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InitialAvatar(name: activity.actorName),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: who, style: const TextStyle(fontWeight: FontWeight.w700)),
                    TextSpan(text: ' ${s.activityText(activity.type, activity.productName)}'),
                  ])),
                  Text('${activity.listName} · ${bn ? toBnDigits(time) : time}',
                      style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                ]),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
