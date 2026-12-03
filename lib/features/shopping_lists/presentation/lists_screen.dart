import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/state_views.dart';
import '../domain/models.dart';
import 'list_providers.dart';
import 'list_widgets.dart';

enum _Filter { active, shared, archived }

final _filterProvider = StateProvider.autoDispose<_Filter>((ref) => _Filter.active);

class ListsScreen extends ConsumerWidget {
  const ListsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final filter = ref.watch(_filterProvider);
    final lists = ref.watch(myListsProvider);

    final hidden = ref.watch(hiddenListsProvider).valueOrNull ?? const <String>{};
    bool keep(ShoppingList l) => switch (filter) {
          _Filter.active => !isShelved(l, hidden),
          _Filter.shared => !isShelved(l, hidden) && l.isShared,
          _Filter.archived => isShelved(l, hidden),
        };

    return Scaffold(
      appBar: AppBar(title: Text(s.navLists)),
      floatingActionButton: FloatingActionButton(
        tooltip: s.newList,
        onPressed: () async {
          final id = await createListFlow(context, ref);
          if (id != null && context.mounted) context.push('/lists/$id');
        },
        child: const Icon(Icons.add),
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: SegmentedButton<_Filter>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: _Filter.active, label: Text(s.filterActive)),
              ButtonSegment(value: _Filter.shared, label: Text(s.filterShared)),
              ButtonSegment(value: _Filter.archived, label: Text(s.filterArchived)),
            ],
            selected: {filter},
            onSelectionChanged: (v) => ref.read(_filterProvider.notifier).state = v.first,
          ),
        ),
        Expanded(
          child: lists.when(
            loading: () => const LoadingView(),
            error: (e, _) => ErrorView(message: s.somethingWrong, error: e, retryLabel: s.retry, onRetry: () => ref.invalidate(myListsProvider)),
            data: (all) {
              final shown = all.where(keep).toList();
              if (shown.isEmpty) {
                return EmptyState(
                  icon: Icons.checklist_rounded,
                  title: s.noLists,
                  body: filter == _Filter.active ? s.noListsBody : null,
                  action: filter == _Filter.active
                      ? FilledButton.icon(
                          style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                          onPressed: () async {
                            final id = await createListFlow(context, ref);
                            if (id != null && context.mounted) context.push('/lists/$id');
                          },
                          icon: const Icon(Icons.add),
                          label: Text(s.newList),
                        )
                      : null,
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 96),
                itemCount: shown.length,
                separatorBuilder: (_, __) => const SizedBox(height: 10),
                itemBuilder: (_, i) => ShoppingListCard(list: shown[i]),
              );
            },
          ),
        ),
      ]),
    );
  }
}
