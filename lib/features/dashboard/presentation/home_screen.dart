import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../shopping_lists/domain/quick_parser.dart';
import '../../shopping_lists/presentation/list_providers.dart';
import '../../shopping_lists/presentation/list_widgets.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final user = ref.watch(currentUserProvider);
    final lang = ref.watch(settingsProvider).languageCode;
    final bn = ref.watch(bnDigitsProvider);
    final now = DateTime.now();
    final dateText = DateFormat('EEEE, d MMMM', lang).format(now);
    final lists = ref.watch(activeListsProvider);
    final theme = Theme.of(context);

    return Scaffold(
      floatingActionButton: FloatingActionButton(
        tooltip: s.newList,
        backgroundColor: AppColors.brand,
        foregroundColor: AppColors.onBrand,
        onPressed: () async {
          final id = await createListFlow(context, ref);
          if (id != null && context.mounted) context.push('/lists/$id');
        },
        child: const Icon(Icons.add),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async => ref.invalidate(myListsProvider),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            children: [
              Row(children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(bn ? toBnDigits(dateText) : dateText,
                        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
                    Text('${s.greeting(now.hour)}, ${user?.displayName ?? ''}',
                        style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  ]),
                ),
                InkWell(
                  customBorder: const CircleBorder(),
                  onTap: () => context.go('/profile'),
                  child: InitialAvatar(name: user?.displayName ?? '?', size: 44, photoUrl: user?.photoUrl),
                ),
              ]),
              const SizedBox(height: 16),
              const _SpendCard(),
              const SizedBox(height: 16),
              const _QuickAdd(),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(child: Text(s.activeLists, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
                TextButton(onPressed: () => context.go('/lists'), child: Text(s.seeAll)),
              ]),
              ...lists.when(
                loading: () => [const Padding(padding: EdgeInsets.all(24), child: LoadingView())],
                error: (e, _) => [ErrorView(message: s.somethingWrong, error: e, retryLabel: s.retry, onRetry: () => ref.invalidate(myListsProvider))],
                data: (items) => items.isEmpty
                    ? [EmptyState(icon: Icons.checklist_rounded, title: s.noLists, body: s.noListsBody)]
                    : [
                        for (final l in items.take(4))
                          Padding(padding: const EdgeInsets.only(bottom: 10), child: ShoppingListCard(list: l)),
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SpendCard extends ConsumerWidget {
  const _SpendCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final lang = ref.watch(settingsProvider).languageCode;
    final stats = ref.watch(thisMonthStatsProvider).valueOrNull;
    final month = DateFormat('MMMM', lang).format(DateTime.now());
    return Material(
      color: AppColors.brand,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: () => context.go('/insights'),
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(s.monthSpend(month), style: const TextStyle(color: AppColors.onBrand, fontWeight: FontWeight.w600))),
              Text(s.details, style: const TextStyle(color: AppColors.onBrand, fontWeight: FontWeight.w600, fontSize: 13)),
            ]),
            const SizedBox(height: 8),
            Text(
              formatTaka(stats?.totalSpent ?? 0, bengaliDigits: bn),
              style: const TextStyle(color: AppColors.onBrand, fontSize: 34, fontWeight: FontWeight.w700, height: 1.2),
            ),
            const SizedBox(height: 4),
            Text(
              s.purchases(formatNumber(stats?.purchaseCount ?? 0, bengaliDigits: bn)),
              style: const TextStyle(color: AppColors.onBrand, fontSize: 13),
            ),
          ]),
        ),
      ),
    );
  }
}

/// Type an item and it goes to the most recently used active list.
class _QuickAdd extends ConsumerStatefulWidget {
  const _QuickAdd();

  @override
  ConsumerState<_QuickAdd> createState() => _QuickAddState();
}

class _QuickAddState extends ConsumerState<_QuickAdd> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final s = ref.read(stringsProvider);
    final text = _controller.text.trim();
    final user = ref.read(currentUserProvider);
    if (text.isEmpty || user == null) return;
    final lists = (ref.read(activeListsProvider).valueOrNull ?? const []).where((l) => l.canEdit(user.uid)).toList();
    if (lists.isEmpty) {
      showMessage(context, s.quickAddNoList);
      return;
    }
    final target = lists.first;
    fireAndReport(context, ref.read(listRepositoryProvider).addProduct(target, QuickParser.parse(text), user), s.somethingWrong);
    _controller.clear();
    showMessage(context, s.addedTo(target.name));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    return TextField(
      controller: _controller,
      textInputAction: TextInputAction.done,
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        hintText: s.quickAddHint,
        prefixIcon: const Icon(Icons.add),
        suffixIcon: IconButton(icon: const Icon(Icons.send_rounded), tooltip: s.create, onPressed: _submit),
      ),
    );
  }
}
