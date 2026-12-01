import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/catalog.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../ai_assistant/domain/suggestion_engine.dart';
import '../../ai_assistant/presentation/assistant_providers.dart';
import '../domain/insights_repository.dart';
import 'insights_providers.dart';

/// Spending for a chosen month: budget, categories, 6-month trend, history.
class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final lang = ref.watch(settingsProvider).languageCode;
    final bn = ref.watch(bnDigitsProvider);
    final month = ref.watch(selectedMonthProvider);
    final now = DateTime.now();
    final isCurrent = month.year == now.year && month.month == now.month;
    final monthLabel = DateFormat('MMMM y', lang).format(month);
    final stats = ref.watch(monthStatsProvider(month));

    void shift(int delta) => ref.read(selectedMonthProvider.notifier).state = DateTime(month.year, month.month + delta);

    return Scaffold(
      appBar: AppBar(
        title: Text(s.navInsights),
        actions: [
          IconButton(tooltip: s.previousMonth, icon: const Icon(Icons.chevron_left), onPressed: () => shift(-1)),
          Center(child: Text(bn ? toBnDigits(monthLabel) : monthLabel, style: const TextStyle(fontWeight: FontWeight.w600))),
          IconButton(tooltip: s.nextMonth, icon: const Icon(Icons.chevron_right), onPressed: isCurrent ? null : () => shift(1)),
        ],
      ),
      body: stats.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: s.somethingWrong, error: e, retryLabel: s.retry, onRetry: () => ref.invalidate(monthStatsProvider(month))),
        data: (m) => ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 32), children: [
          _BudgetCard(month: month, isCurrent: isCurrent),
          if (isCurrent) _TipsCard(month: month),
          const SizedBox(height: 14),
          _CategoryCard(month: month),
          const SizedBox(height: 14),
          _TrendCard(month: month),
          const SizedBox(height: 14),
          _HistoryCard(month: month),
        ]),
      ),
    );
  }
}

class _BudgetCard extends ConsumerWidget {
  const _BudgetCard({required this.month, required this.isCurrent});
  final DateTime month;
  final bool isCurrent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final stats = ref.watch(monthStatsProvider(month)).valueOrNull;
    final budget = ref.watch(budgetProvider(month)).valueOrNull ?? const Budget();
    final history = ref.watch(historyProvider(month)).valueOrNull ?? const <MonthTotal>[];
    if (stats == null) return const SizedBox.shrink();

    final usage = budgetUsage(stats, budget);
    final previous = history.length >= 2 ? history[history.length - 2].total : null;
    final diff = previous == null || previous == 0 ? null : stats.totalSpent - previous;
    final hint = suggestedBudget(history, month);

    Widget? warning;
    if (usage != null && usage >= 0.8) {
      final over = usage >= 1;
      warning = Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(color: AppColors.warningBg, borderRadius: BorderRadius.circular(10)),
        child: Row(children: [
          const Icon(Icons.warning_amber_rounded, size: 18, color: AppColors.warningText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              over
                  ? s.budgetOver(formatTaka(stats.totalSpent - budget.amount!, bengaliDigits: bn))
                  : s.budgetNear(formatNumber((usage * 100).round(), bengaliDigits: bn)),
              style: const TextStyle(color: AppColors.warningText, fontSize: 13),
            ),
          ),
        ]),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(s.totalSpent, style: theme.textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant))),
            TextButton(
              onPressed: () => _editBudget(context, ref, budget, hint),
              child: Text(budget.isSet ? s.editBudget : s.setBudget),
            ),
          ]),
          Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
            Text(formatTaka(stats.totalSpent, bengaliDigits: bn), style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
            if (budget.isSet) ...[
              const SizedBox(width: 8),
              Text('/ ${formatTaka(budget.amount!, bengaliDigits: bn)}', style: TextStyle(color: scheme.onSurfaceVariant)),
            ],
          ]),
          if (usage != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(5),
              child: LinearProgressIndicator(
                value: usage.clamp(0, 1).toDouble(),
                minHeight: 10,
                color: usage >= 1 ? AppColors.warningText : scheme.primaryContainer,
                backgroundColor: scheme.outlineVariant,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              usage < 1
                  ? s.budgetLeft(formatTaka(budget.amount! - stats.totalSpent, bengaliDigits: bn))
                  : s.budgetUsedAll,
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
          const SizedBox(height: 6),
          Text(
            [
              s.purchases(formatNumber(stats.purchaseCount, bengaliDigits: bn)),
              if (diff != null)
                diff >= 0
                    ? s.moreThanLastMonth(formatTaka(diff, bengaliDigits: bn))
                    : s.lessThanLastMonth(formatTaka(-diff, bengaliDigits: bn)),
            ].join(' · '),
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          ),
          if (warning != null) ...[const SizedBox(height: 10), warning],
          if (!budget.isSet && hint != null && isCurrent) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(12)),
              child: Row(children: [
                Icon(Icons.lightbulb_outline, color: scheme.onSecondaryContainer),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(s.budgetHint(formatTaka(hint, bengaliDigits: bn)),
                      style: TextStyle(color: scheme.onSecondaryContainer, fontSize: 13)),
                ),
              ]),
            ),
          ],
        ]),
      ),
    );
  }

  Future<void> _editBudget(BuildContext context, WidgetRef ref, Budget budget, num? hint) async {
    final s = ref.read(stringsProvider);
    final user = ref.read(currentUserProvider);
    if (user == null) return;
    final initial = budget.amount ?? hint;
    final text = await askText(
      context,
      title: s.monthlyBudget,
      label: s.budgetAmount,
      initial: initial == null ? '' : formatNumber(initial, bengaliDigits: false).replaceAll(',', ''),
      confirmLabel: s.save,
      cancelLabel: s.cancel,
    );
    if (text == null || !context.mounted) return;
    final amount = parseNumber(text);
    fireAndReport(context, ref.read(insightsRepositoryProvider).setBudget(user.uid, month, amount), s.somethingWrong);
  }
}

class _CategoryCard extends ConsumerWidget {
  const _CategoryCard({required this.month});
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final lang = ref.watch(settingsProvider).languageCode;
    final bn = ref.watch(bnDigitsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final m = ref.watch(monthStatsProvider(month)).valueOrNull;
    if (m == null) return const SizedBox.shrink();
    final entries = m.byCategory.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    final max = entries.isEmpty ? 1 : entries.first.value;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.byCategory, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          if (entries.isEmpty) Text(s.noSpendYet, style: TextStyle(color: scheme.onSurfaceVariant)),
          for (final e in entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Row(children: [
                SizedBox(width: 96, child: Text(Catalog.category(e.key).label(lang == 'bn'))),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: max == 0 ? 0 : (e.value / max).toDouble(),
                      minHeight: 10,
                      color: scheme.primaryContainer,
                      backgroundColor: scheme.outlineVariant,
                    ),
                  ),
                ),
                SizedBox(
                  width: 76,
                  child: Text(formatTaka(e.value, bengaliDigits: bn), textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}

/// Six bars, the selected month highlighted. Plain widgets, no chart package.
class _TrendCard extends ConsumerWidget {
  const _TrendCard({required this.month});
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final lang = ref.watch(settingsProvider).languageCode;
    final bn = ref.watch(bnDigitsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final history = ref.watch(historyProvider(month)).valueOrNull;
    if (history == null) return const SizedBox.shrink();
    final max = history.fold<num>(0, (a, m) => m.total > a ? m.total : a);
    const chartHeight = 120.0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(s.lastSixMonths, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          SizedBox(
            height: chartHeight + 40,
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              for (final m in history)
                Expanded(
                  child: Semantics(
                    label: '${DateFormat('MMMM', lang).format(m.month)}: ${formatTaka(m.total, bengaliDigits: bn)}',
                    child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                      Container(
                        margin: const EdgeInsets.symmetric(horizontal: 5),
                        height: max == 0 ? 2 : (chartHeight * m.total / max).clamp(2, chartHeight).toDouble(),
                        decoration: BoxDecoration(
                          color: m.month == month ? scheme.primaryContainer : scheme.primaryContainer.withValues(alpha: 0.35),
                          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        DateFormat('MMM', lang).format(m.month),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: m.month == month ? FontWeight.w700 : FontWeight.w400,
                          color: m.month == month ? scheme.onSurface : scheme.onSurfaceVariant,
                        ),
                      ),
                    ]),
                  ),
                ),
            ]),
          ),
        ]),
      ),
    );
  }
}

class _HistoryCard extends ConsumerWidget {
  const _HistoryCard({required this.month});
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final lang = ref.watch(settingsProvider).languageCode;
    final bn = ref.watch(bnDigitsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final expenses = ref.watch(expensesProvider(month));

    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
          child: Text(s.expenseHistory, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ),
        ...expenses.when(
          loading: () => [const Padding(padding: EdgeInsets.all(24), child: LoadingView())],
          error: (e, _) => [Padding(padding: const EdgeInsets.all(16), child: Text(ErrorView.describe(e)))],
          data: (items) => items.isEmpty
              ? [Padding(padding: const EdgeInsets.all(16), child: Text(s.noSpendYet, style: TextStyle(color: scheme.onSurfaceVariant)))]
              : [
                  for (final x in items)
                    ListTile(
                      onTap: x.listId.isEmpty ? null : () => context.push('/lists/${x.listId}'),
                      title: Text(x.productName.isEmpty ? Catalog.category(x.categoryId).label(lang == 'bn') : x.productName),
                      subtitle: Text([
                        if (x.listName.isNotEmpty) x.listName,
                        if (x.purchasedAt != null)
                          bn
                              ? toBnDigits(DateFormat('d MMM', lang).format(x.purchasedAt!))
                              : DateFormat('d MMM', lang).format(x.purchasedAt!),
                      ].join(' · ')),
                      trailing: Text(formatTaka(x.amount, bengaliDigits: bn), style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                ],
        ),
      ]),
    );
  }
}

/// Rule-based spending tips for the current month (Phase 9).
class _TipsCard extends ConsumerWidget {
  const _TipsCard({required this.month});
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!ref.watch(smartOnProvider)) return const SizedBox.shrink();
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final lang = ref.watch(settingsProvider).languageCode;
    final scheme = Theme.of(context).colorScheme;
    final thisMonth = ref.watch(monthStatsProvider(month)).valueOrNull;
    final lastMonth = ref.watch(monthStatsProvider(DateTime(month.year, month.month - 1))).valueOrNull;
    final budget = ref.watch(budgetProvider(month)).valueOrNull;
    if (thisMonth == null || lastMonth == null) return const SizedBox.shrink();

    final tips = SuggestionEngine.spendingTips(thisMonth: thisMonth, lastMonth: lastMonth, budget: budget?.amount, now: DateTime.now());
    if (tips.isEmpty) return const SizedBox.shrink();
    String taka(num v) => formatTaka(v.round(), bengaliDigits: bn);
    String cat(String? id) => Catalog.category(id).label(lang == 'bn');
    String text(SpendingTip t) => switch (t.kind) {
          TipKind.dailyAllowance => s.tipDailyAllowance(taka(t.amount), formatNumber(t.days, bengaliDigits: bn)),
          TipKind.overPace => s.tipOverPace(taka(t.amount), taka(t.amount2)),
          TipKind.topCategory => s.tipTopCategory(cat(t.categoryId), formatNumber((t.share * 100).round(), bengaliDigits: bn)),
          TipKind.categoryRise => s.tipCategoryRise(cat(t.categoryId), taka(t.amount)),
        };

    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: scheme.secondaryContainer, borderRadius: BorderRadius.circular(16)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.auto_awesome, size: 18, color: scheme.onSecondaryContainer),
            const SizedBox(width: 8),
            Text(s.smartTips, style: TextStyle(fontWeight: FontWeight.w700, color: scheme.onSecondaryContainer)),
          ]),
          for (final t in tips.take(3))
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('• ${text(t)}', style: TextStyle(color: scheme.onSecondaryContainer, height: 1.5)),
            ),
        ]),
      ),
    );
  }
}
