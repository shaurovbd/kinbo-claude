import '../../shopping_lists/domain/models.dart';
import '../../../core/utils/formatters.dart';

/// On-device, rule-based shopping assistant. No network, no API keys: it
/// only looks at the user's own purchase history and monthly totals.

/// One past purchase.
class PurchaseRecord {
  const PurchaseRecord({required this.name, required this.categoryId, required this.date});
  final String name;
  final String categoryId;
  final DateTime date;
}

/// An item worth suggesting.
class ItemSuggestion {
  const ItemSuggestion({
    required this.name,
    required this.categoryId,
    required this.timesBought,
    required this.lastBought,
    required this.dueSoon,
  });

  final String name;
  final String categoryId;
  final int timesBought;
  final DateTime lastBought;

  /// Bought regularly and it has been about as long as the usual gap.
  final bool dueSoon;
}

abstract final class SuggestionEngine {
  /// Same item, different words: Bangla and English names, spacing, case.
  static const _synonyms = <String, String>{
    'egg': 'ডিম', 'eggs': 'ডিম', 'dim': 'ডিম',
    'rice': 'চাল', 'chal': 'চাল',
    'milk': 'দুধ', 'dudh': 'দুধ',
    'oil': 'তেল', 'soybean oil': 'সয়াবিন তেল',
    'potato': 'আলু', 'potatoes': 'আলু', 'alu': 'আলু',
    'onion': 'পেঁয়াজ', 'onions': 'পেঁয়াজ', 'piyaj': 'পেঁয়াজ', 'peyaj': 'পেঁয়াজ',
    'garlic': 'রসুন', 'tomato': 'টমেটো', 'tomatoes': 'টমেটো',
    'sugar': 'চিনি', 'salt': 'লবণ', 'lentil': 'ডাল', 'lentils': 'ডাল', 'dal': 'ডাল',
    'chicken': 'মুরগি', 'fish': 'মাছ', 'beef': 'গরুর মাংস', 'bread': 'পাউরুটি',
    'banana': 'কলা', 'bananas': 'কলা', 'soap': 'সাবান', 'tea': 'চা',
    'পেয়াজ': 'পেঁয়াজ', 'পিঁয়াজ': 'পেঁয়াজ', 'পিয়াজ': 'পেঁয়াজ', 'pyaj': 'পেঁয়াজ', 'piaj': 'পেঁয়াজ', 'রশুন': 'রসুন', 'roshun': 'রসুন', 'rosun': 'রসুন', 'ada': 'আদা', 'ginger': 'আদা', 'chaal': 'চাল', 'aloo': 'আলু', 'begun': 'বেগুন', 'morich': 'মরিচ',
  };

  /// Key used to compare names: trimmed, lower case, single spaces, and
  /// English or Banglish words mapped to the Bangla name.
  static String normalize(String name) {
    final key = normalizeBangla(name.trim().toLowerCase()).replaceAll(RegExp(r'\s+'), ' ');
    return _synonymsNormalized[key] ?? key;
  }

  static final _synonymsNormalized = {
    for (final e in _synonyms.entries) normalizeBangla(e.key): normalizeBangla(e.value),
  };

  static bool sameItem(String a, String b) => normalize(a) == normalize(b);

  /// Items bought at least [minTimes] times that are not already waiting on
  /// the list, most likely first: due-soon items, then by how often.
  static List<ItemSuggestion> frequentItems(
    List<PurchaseRecord> history, {
    required Iterable<String> alreadyOnList,
    required DateTime now,
    int minTimes = 2,
    int limit = 8,
  }) {
    final onList = alreadyOnList.map(normalize).toSet();
    final groups = <String, List<PurchaseRecord>>{};
    for (final r in history) {
      if (r.name.trim().isEmpty) continue;
      groups.putIfAbsent(normalize(r.name), () => []).add(r);
    }
    final out = <ItemSuggestion>[];
    groups.forEach((key, records) {
      if (records.length < minTimes || onList.contains(key)) return;
      records.sort((a, b) => a.date.compareTo(b.date));
      // Count shopping trips, not lines: same item twice in a day is one.
      final days = <DateTime>[];
      for (final r in records) {
        final d = DateTime(r.date.year, r.date.month, r.date.day);
        if (days.isEmpty || days.last != d) days.add(d);
      }
      if (days.length < minTimes) return;
      final gaps = [for (var i = 1; i < days.length; i++) days[i].difference(days[i - 1]).inDays];
      final avgGap = gaps.reduce((a, b) => a + b) / gaps.length;
      final sinceLast = now.difference(days.last).inDays;
      final latest = records.last;
      out.add(ItemSuggestion(
        name: latest.name.trim(),
        categoryId: latest.categoryId,
        timesBought: days.length,
        lastBought: latest.date,
        dueSoon: avgGap >= 1 && sinceLast >= avgGap * 0.9,
      ));
    });
    out.sort((a, b) {
      if (a.dueSoon != b.dueSoon) return a.dueSoon ? -1 : 1;
      final byCount = b.timesBought.compareTo(a.timesBought);
      return byCount != 0 ? byCount : b.lastBought.compareTo(a.lastBought);
    });
    return out.take(limit).toList();
  }

  /// The category this user last gave an item with the same name, if any.
  static String? learnedCategory(List<PurchaseRecord> history, String name) {
    final key = normalize(name);
    PurchaseRecord? latest;
    for (final r in history) {
      if (normalize(r.name) == key && (latest == null || r.date.isAfter(latest.date))) latest = r;
    }
    final cat = latest?.categoryId;
    return cat == null || cat == 'other' ? null : cat;
  }

  /// Uses the learned category when the quick parser could not guess one.
  static ProductDraft withLearnedCategory(ProductDraft draft, List<PurchaseRecord> history) {
    if (draft.categoryId != 'other') return draft;
    final learned = learnedCategory(history, draft.name);
    if (learned == null) return draft;
    return ProductDraft(
      name: draft.name,
      quantity: draft.quantity,
      unit: draft.unit,
      categoryId: learned,
      estimatedPrice: draft.estimatedPrice,
      note: draft.note,
      brand: draft.brand,
      barcode: draft.barcode,
      iconKey: draft.iconKey,
    );
  }

  /// Spending tips for the current month, most useful first.
  static List<SpendingTip> spendingTips({
    required MonthlyStats thisMonth,
    required MonthlyStats lastMonth,
    required num? budget,
    required DateTime now,
  }) {
    final tips = <SpendingTip>[];
    final spent = thisMonth.totalSpent;
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final day = now.day;
    final daysLeft = daysInMonth - day + 1;

    if (budget != null && budget > 0) {
      final remaining = budget - spent;
      if (remaining > 0) {
        tips.add(SpendingTip.dailyAllowance(perDay: remaining / daysLeft, days: daysLeft));
      }
      if (day >= 5 && spent > 0) {
        final projected = spent / day * daysInMonth;
        if (projected > budget * 1.05) {
          tips.add(SpendingTip.overPace(projected: projected, over: projected - budget));
        }
      }
    }

    if (spent > 0) {
      final top = thisMonth.byCategory.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
      if (top.isNotEmpty && top.first.value / spent >= 0.35 && top.length > 1) {
        tips.add(SpendingTip.topCategory(categoryId: top.first.key, share: top.first.value / spent));
      }
      MapEntry<String, num>? biggestRise;
      num rise = 0;
      for (final e in thisMonth.byCategory.entries) {
        final before = lastMonth.byCategory[e.key] ?? 0;
        if (before <= 0) continue;
        final diff = e.value - before;
        if (diff >= 500 && diff / before >= 0.3 && diff > rise) {
          rise = diff;
          biggestRise = e;
        }
      }
      if (biggestRise != null) {
        tips.add(SpendingTip.categoryRise(categoryId: biggestRise.key, increase: rise));
      }
    }
    return tips;
  }
}

enum TipKind { dailyAllowance, overPace, topCategory, categoryRise }

class SpendingTip {
  const SpendingTip._(this.kind, {this.amount = 0, this.amount2 = 0, this.share = 0, this.days = 0, this.categoryId});

  factory SpendingTip.dailyAllowance({required num perDay, required int days}) =>
      SpendingTip._(TipKind.dailyAllowance, amount: perDay, days: days);
  factory SpendingTip.overPace({required num projected, required num over}) =>
      SpendingTip._(TipKind.overPace, amount: projected, amount2: over);
  factory SpendingTip.topCategory({required String categoryId, required double share}) =>
      SpendingTip._(TipKind.topCategory, categoryId: categoryId, share: share);
  factory SpendingTip.categoryRise({required String categoryId, required num increase}) =>
      SpendingTip._(TipKind.categoryRise, categoryId: categoryId, amount: increase);

  final TipKind kind;
  final num amount;
  final num amount2;
  final double share;
  final int days;
  final String? categoryId;
}
