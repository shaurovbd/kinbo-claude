import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/catalog.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/home_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../insights/domain/home_summary.dart';
import '../../insights/domain/insights_repository.dart';
import '../../insights/presentation/insights_providers.dart';
import '../../shopping_lists/domain/models.dart';

/// This week by day, the month's budget, and the month by category.
class HomeSpending extends ConsumerWidget {
  const HomeSpending({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = HomeColors.of(context);
    final now = DateTime.now();
    final month = DateTime(now.year, now.month);
    final start = weekStart(now);
    final expenses = [
      ...?ref.watch(expensesProvider(month)).valueOrNull,
      // A week that began last month needs that month too.
      if (start.isBefore(month)) ...?ref.watch(expensesProvider(DateTime(start.year, start.month))).valueOrNull,
    ];
    final stats = ref.watch(monthStatsProvider(month)).valueOrNull ?? MonthlyStats.empty;
    final budget = ref.watch(budgetProvider(month)).valueOrNull ?? const Budget();

    final week = _Week(totals: weekTotals(expenses, now), today: now.difference(start).inDays.clamp(0, 6).toInt());
    final left = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      week,
      const SizedBox(height: 10),
      _BudgetLine(stats: stats, budget: budget),
    ]);
    final right = _Month(stats: stats, month: month);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          boxShadow: [BoxShadow(color: c.shadow, blurRadius: 24, offset: const Offset(0, 8))],
        ),
        child: Material(
          color: c.card,
          borderRadius: BorderRadius.circular(22),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => context.go('/insights'),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: LayoutBuilder(builder: (context, box) {
                final roomy = box.maxWidth >= 270 && MediaQuery.textScalerOf(context).scale(14) <= 18;
                return roomy
                    ? Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Expanded(child: left),
                        const SizedBox(width: 18),
                        SizedBox(width: (box.maxWidth * 0.38).clamp(118.0, 170.0).toDouble(), child: right),
                      ])
                    : Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [left, const SizedBox(height: 18), right]);
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _Week extends ConsumerWidget {
  const _Week({required this.totals, required this.today});

  final List<num> totals;
  final int today;

  static const _height = 72.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final c = HomeColors.of(context);
    final text = Theme.of(context).textTheme;
    final sum = totals.fold<num>(0, (a, b) => a + b);
    final most = totals.fold<num>(0, math.max);
    String taka(num v) => formatTaka(v, bengaliDigits: bn);

    Widget bar(int i) {
      final value = totals[i];
      final height = most <= 0 || value <= 0 ? 0.0 : math.max(value / most * _height, 3.0);
      return Expanded(
        child: Semantics(
          label: '${s.weekDays[i]} ${taka(value)}',
          excludeSemantics: true,
          child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
            if (i == today && value > 0)
              SizedBox(
                height: 18,
                child: OverflowBox(
                  maxWidth: 72,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(taka(value),
                        maxLines: 1, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: c.ink, height: 1.2)),
                  ),
                ),
              ),
            Container(
              width: 16,
              height: height,
              decoration: BoxDecoration(
                color: i == today ? c.today : c.otherDay,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
              ),
            ),
            Container(height: 1, color: c.track),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                s.weekDays[i],
                style: TextStyle(
                  fontSize: 11.5,
                  color: i == today ? c.ink : c.inkSoft,
                  fontWeight: i == today ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ]),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(s.thisWeek, style: text.bodySmall?.copyWith(color: c.inkSoft)),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(taka(sum), style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700, color: c.ink)),
      ),
      const SizedBox(height: 4),
      IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          // Keeps the row as tall as the tallest bar can get.
          const SizedBox(height: _height + 18 + 24),
          for (var i = 0; i < 7; i++) bar(i),
        ]),
      ),
    ]);
  }
}

class _BudgetLine extends ConsumerWidget {
  const _BudgetLine({required this.stats, required this.budget});

  final MonthlyStats stats;
  final Budget budget;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final c = HomeColors.of(context);
    final soft = Theme.of(context).textTheme.bodySmall?.copyWith(color: c.inkSoft);
    final strong = soft?.copyWith(color: c.ink, fontWeight: FontWeight.w600);
    final usage = budgetUsage(stats, budget);
    if (usage == null) {
      return TextButton(
        style: TextButton.styleFrom(foregroundColor: c.link, padding: EdgeInsets.zero, minimumSize: const Size(48, 48)),
        onPressed: () => context.go('/insights'),
        child: Text(s.setBudget),
      );
    }
    final over = usage >= 1;
    Widget line(Widget a, Widget b) => Row(children: [Expanded(child: a), const SizedBox(width: 6), b]);
    return Column(children: [
      line(
        Text('${s.budget} ${formatTaka(budget.amount!, bengaliDigits: bn)}', style: soft, maxLines: 1, overflow: TextOverflow.ellipsis),
        Text('${formatNumber((usage * 100).round(), bengaliDigits: bn)}%', style: strong),
      ),
      ExcludeSemantics(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: usage.clamp(0, 1).toDouble(),
            minHeight: 6,
            color: over ? (c.dark ? const Color(0xFFFFB46B) : AppColors.warningText) : c.today,
            backgroundColor: c.track,
          ),
        ),
      ),
      over
          ? line(Text(s.budgetUsedAll, style: strong), Icon(Icons.warning_amber_rounded, size: 16, color: c.ink))
          : line(Text(s.left, style: soft), Text(formatTaka(budget.amount! - stats.totalSpent, bengaliDigits: bn), style: strong)),
    ]);
  }
}

class _Month extends ConsumerWidget {
  const _Month({required this.stats, required this.month});

  final MonthlyStats stats;
  final DateTime month;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final lang = ref.watch(settingsProvider).languageCode;
    final c = HomeColors.of(context);
    final text = Theme.of(context).textTheme;
    final slices = spendSlices(stats, order: HomeColors.categoryOrder);
    final shares = percentages([for (final x in slices) x.amount]);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(DateFormat('MMMM', lang).format(month), style: text.bodySmall?.copyWith(color: c.inkSoft)),
      const SizedBox(height: 4),
      Center(
        child: SizedBox.square(
          dimension: 112,
          child: CustomPaint(
            painter: _DonutPainter(
              amounts: [for (final x in slices) x.amount.toDouble()],
              colors: [for (final x in slices) c.category(x.categoryId)],
              track: c.track,
            ),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(formatTaka(stats.totalSpent, bengaliDigits: bn),
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: c.ink, height: 1.3)),
                  Text(s.totalSpent, style: TextStyle(fontSize: 11, color: c.inkSoft, height: 1.3)),
                ]),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 6),
      if (slices.isEmpty) Text(s.noSpendYet, style: text.bodySmall?.copyWith(color: c.inkSoft)),
      for (final (i, x) in slices.indexed)
        Row(children: [
          Container(
            width: 9,
            height: 9,
            margin: const EdgeInsets.only(right: 6),
            decoration: BoxDecoration(color: c.category(x.categoryId), borderRadius: BorderRadius.circular(3)),
          ),
          Expanded(
            child: Text(Catalog.category(x.categoryId).label(s.bn),
                maxLines: 1, overflow: TextOverflow.ellipsis, style: text.bodySmall?.copyWith(color: c.ink)),
          ),
          Text('${formatNumber(shares[i], bengaliDigits: bn)}%',
              style: text.bodySmall?.copyWith(color: c.ink, fontWeight: FontWeight.w600)),
        ]),
    ]);
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter({required this.amounts, required this.colors, required this.track});

  final List<double> amounts;
  final List<Color> colors;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    const width = 13.0;
    final radius = size.shortestSide / 2 - width / 2;
    final rect = Rect.fromCircle(center: size.center(Offset.zero), radius: radius);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    final total = amounts.fold<double>(0, (a, b) => a + b);
    if (total <= 0) {
      canvas.drawArc(rect, 0, 2 * math.pi, false, paint..color = track);
      return;
    }
    // A 2 px gap between slices; a single slice is a full ring.
    final gap = amounts.length > 1 ? 2 / radius : 0.0;
    var start = -math.pi / 2;
    for (var i = 0; i < amounts.length; i++) {
      final sweep = amounts[i] / total * 2 * math.pi;
      canvas.drawArc(rect, start, math.max(sweep - gap, 0.01), false, paint..color = colors[i]);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter old) => true;
}
