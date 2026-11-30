import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/catalog.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/state_views.dart';
import '../../shopping_lists/presentation/list_providers.dart';

/// This month's spending by category. Budgets, history and charts are
/// Phase 7; this screen already shows real totals from monthlyStats.
class InsightsScreen extends ConsumerWidget {
  const InsightsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final lang = ref.watch(settingsProvider).languageCode;
    final bn = ref.watch(bnDigitsProvider);
    final stats = ref.watch(thisMonthStatsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final month = DateFormat('MMMM y', lang).format(DateTime.now());

    return Scaffold(
      appBar: AppBar(title: Text(s.navInsights)),
      body: stats.when(
        loading: () => const LoadingView(),
        error: (e, _) => ErrorView(message: s.somethingWrong, error: e, retryLabel: s.retry, onRetry: () => ref.invalidate(thisMonthStatsProvider)),
        data: (m) {
          final entries = m.byCategory.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
          final max = entries.isEmpty ? 1 : entries.first.value;
          return ListView(padding: const EdgeInsets.fromLTRB(16, 4, 16, 24), children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('${s.totalSpent} · ${bn ? toBnDigits(month) : month}',
                      style: theme.textTheme.labelLarge?.copyWith(color: scheme.onSurfaceVariant)),
                  const SizedBox(height: 6),
                  Text(formatTaka(m.totalSpent, bengaliDigits: bn),
                      style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w700)),
                  Text(s.purchases(formatNumber(m.purchaseCount, bengaliDigits: bn)),
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                ]),
              ),
            ),
            const SizedBox(height: 14),
            Card(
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
                          child: Text(formatTaka(e.value, bengaliDigits: bn),
                              textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ]),
                    ),
                ]),
              ),
            ),
          ]);
        },
      ),
    );
  }
}
