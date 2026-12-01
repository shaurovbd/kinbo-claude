import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/ai_assistant/domain/suggestion_engine.dart';
import 'package:kinbo/features/shopping_lists/domain/models.dart';

PurchaseRecord p(String name, String cat, DateTime d) => PurchaseRecord(name: name, categoryId: cat, date: d);

void main() {
  final now = DateTime(2026, 12, 1);

  test('normalize treats English, Banglish and Bangla names as one item', () {
    expect(SuggestionEngine.sameItem('Eggs', 'ডিম'), isTrue);
    expect(SuggestionEngine.sameItem(' piyaj ', 'পেঁয়াজ'), isTrue);
    expect(SuggestionEngine.sameItem('চাল', 'ডাল'), isFalse);
  });

  test('frequentItems: bought on 2+ days, not on the list, due items first', () {
    final history = [
      // Eggs every ~7 days, last 8 days ago → due.
      p('ডিম', 'dairy_eggs', DateTime(2026, 11, 9)),
      p('ডিম', 'dairy_eggs', DateTime(2026, 11, 16)),
      p('eggs', 'dairy_eggs', DateTime(2026, 11, 23)),
      // Rice monthly, last 2 days ago → not due.
      p('চাল', 'grocery', DateTime(2026, 10, 29)),
      p('চাল', 'grocery', DateTime(2026, 11, 29)),
      // Bought once → ignored.
      p('কেক', 'other', DateTime(2026, 11, 20)),
      // Already on the list → ignored.
      p('দুধ', 'dairy_eggs', DateTime(2026, 11, 1)),
      p('দুধ', 'dairy_eggs', DateTime(2026, 11, 15)),
    ];
    final out = SuggestionEngine.frequentItems(history, alreadyOnList: ['milk'], now: now);
    expect(out.map((s) => s.name).toList(), ['eggs', 'চাল']);
    expect(out.first.dueSoon, isTrue);
    expect(out.first.timesBought, 3);
    expect(out.last.dueSoon, isFalse);
  });

  test('learned category is applied only when the parser had none', () {
    final history = [p('নুডলস', 'grocery', DateTime(2026, 11, 1))];
    final guessed = SuggestionEngine.withLearnedCategory(const ProductDraft(name: 'নুডলস'), history);
    expect(guessed.categoryId, 'grocery');
    final kept = SuggestionEngine.withLearnedCategory(const ProductDraft(name: 'নুডলস', categoryId: 'fruits'), history);
    expect(kept.categoryId, 'fruits');
  });

  test('spending tips: daily allowance, over pace, top category, rise', () {
    const thisMonth = MonthlyStats(totalSpent: 6000, byCategory: {'fish_meat': 3000, 'grocery': 3000}, purchaseCount: 10);
    const lastMonth = MonthlyStats(totalSpent: 9000, byCategory: {'fish_meat': 1500, 'grocery': 7500}, purchaseCount: 20);
    final tips = SuggestionEngine.spendingTips(
      thisMonth: thisMonth,
      lastMonth: lastMonth,
      budget: 10000,
      now: DateTime(2026, 11, 10), // 30-day month, day 10
    );
    final kinds = tips.map((t) => t.kind).toList();
    expect(kinds, containsAll([TipKind.dailyAllowance, TipKind.overPace, TipKind.topCategory, TipKind.categoryRise]));
    final allowance = tips.firstWhere((t) => t.kind == TipKind.dailyAllowance);
    expect(allowance.days, 21);
    expect(allowance.amount, closeTo(4000 / 21, 0.01));
    final rise = tips.firstWhere((t) => t.kind == TipKind.categoryRise);
    expect(rise.categoryId, 'fish_meat');
  });

  test('normalize ignores how য় was typed', () {
    expect(SuggestionEngine.sameItem('ময়দা', 'ময়দা'), isTrue);
    expect(SuggestionEngine.sameItem('গুড়', 'গুড়'), isTrue); // গুড়
  });
}

