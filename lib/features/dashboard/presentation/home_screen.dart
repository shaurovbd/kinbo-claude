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
import '../../ai_assistant/domain/suggestion_engine.dart';
import '../../ai_assistant/presentation/assistant_providers.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../quick_input/presentation/voice_input_sheet.dart';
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
    final now = DateTime.now();
    final thisMonth = DateTime(now.year, now.month);
    final stats = ref.watch(monthStatsProvider(thisMonth)).valueOrNull;
    final budget = ref.watch(budgetProvider(thisMonth)).valueOrNull;
    final usage = stats == null || budget == null ? null : budgetUsage(stats, budget);
    final month = DateFormat('MMMM', lang).format(now);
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
            if (usage != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: usage.clamp(0, 1).toDouble(),
                  minHeight: 8,
                  color: AppColors.onBrand,
                  backgroundColor: AppColors.onBrand.withValues(alpha: 0.18),
                ),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              usage == null
                  ? s.purchases(formatNumber(stats?.purchaseCount ?? 0, bengaliDigits: bn))
                  : '${s.monthlyBudget} ${formatTaka(budget!.amount!, bengaliDigits: bn)} · '
                      '${formatNumber((usage * 100).round(), bengaliDigits: bn)}% · '
                      '${usage < 1 ? s.budgetLeft(formatTaka(budget.amount! - stats!.totalSpent, bengaliDigits: bn)) : s.budgetUsedAll}',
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
    final history = ref.read(purchaseHistoryProvider).valueOrNull ?? const <PurchaseRecord>[];
    fireAndReport(
      context,
      ref.read(listRepositoryProvider).addProduct(target, SuggestionEngine.withLearnedCategory(QuickParser.parse(text), history), user),
      s.somethingWrong,
    );
    _controller.clear();
    showMessage(context, s.addedTo(target.name));
  }

  Future<void> _voice() async {
    final s = ref.read(stringsProvider);
    final bn = ref.read(bnDigitsProvider);
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    final lists = (ref.read(activeListsProvider).valueOrNull ?? const []).where((l) => l.canEdit(user.uid)).toList();
    if (lists.isEmpty) {
      showMessage(context, s.quickAddNoList);
      return;
    }
    final items = await showVoiceInput(context);
    if (items == null || items.isEmpty || !mounted) return;
    final target = lists.first;
    final history = ref.read(purchaseHistoryProvider).valueOrNull ?? const <PurchaseRecord>[];
    for (final draft in items) {
      fireAndReport(
        context,
        ref.read(listRepositoryProvider).addProduct(target, SuggestionEngine.withLearnedCategory(draft, history), user),
        s.somethingWrong,
      );
    }
    showMessage(context, s.addedCount(formatNumber(items.length, bengaliDigits: bn), target.name));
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
        suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
          IconButton(icon: const Icon(Icons.mic_none), tooltip: s.voiceInput, onPressed: _voice),
          IconButton(icon: const Icon(Icons.send_rounded), tooltip: s.create, onPressed: _submit),
        ]),
      ),
    );
  }
}
