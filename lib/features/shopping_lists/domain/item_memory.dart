import '../../../core/utils/safe_parse.dart';
import '../../ai_assistant/domain/suggestion_engine.dart';
import 'models.dart';
import 'quick_parser.dart';

/// What Kinbo remembers about an item this person adds: how much, which
/// unit and category, and what it last cost. Stored per person under
/// users/{uid}/itemMemory, so nothing is shared with other list members.
class RememberedItem {
  const RememberedItem({
    required this.name,
    required this.quantity,
    required this.unit,
    required this.categoryId,
    this.uses = 0,
    this.lastPrice,
    this.priceQuantity,
    this.priceUnit,
    this.updatedAt,
    this.iconKey,
    this.brand,
    this.brands = const [],
  });

  final String name;
  final num quantity;
  final String unit;
  final String categoryId;
  final int uses;

  /// What was paid last time, for [priceQuantity] [priceUnit].
  final num? lastPrice;
  final num? priceQuantity;
  final String? priceUnit;
  final DateTime? updatedAt;

  /// The picture this person chose for the item, if any.
  final String? iconKey;

  /// The brand used last time, and every brand used for this item.
  final String? brand;
  final List<String> brands;

  /// The item's brands, the last one used first.
  List<String> get brandsRecentFirst {
    final last = brand?.trim();
    return [
      if (last != null && last.isNotEmpty) last,
      for (final b in brands.reversed) if (b.trim().isNotEmpty && b.trim() != last) b.trim(),
    ];
  }

  factory RememberedItem.fromMap(Map<String, Object?> d) => RememberedItem(
        name: str(d['name']),
        quantity: numOr(d['quantity'], 1),
        unit: str(d['unit'], 'pcs'),
        categoryId: str(d['categoryId'], 'other'),
        uses: intOr(d['uses']),
        lastPrice: numOrNull(d['lastPrice']),
        priceQuantity: numOrNull(d['priceQuantity']),
        priceUnit: strOrNull(d['priceUnit']),
        updatedAt: dateOrNull(d['updatedAt']),
        iconKey: strOrNull(d['iconKey']),
        brand: strOrNull(d['brand']),
        brands: d['brands'] is List ? [for (final b in d['brands'] as List) if (b is String) b] : const [],
      );

  /// A price for [quantity] [unit], from the last one paid, or null when the
  /// units differ or no price is known.
  num? priceFor(num quantity, String unit) {
    final paid = lastPrice, per = priceQuantity;
    if (paid == null || paid <= 0 || per == null || per <= 0 || priceUnit != unit) return null;
    return (paid / per * quantity).round();
  }
}

abstract final class ItemMemory {
  /// The key an item is remembered under: the same for "ডিম", "Eggs" and
  /// " ডিম ". Null for names that cannot be a Firestore document id.
  static String? key(String name) {
    final k = SuggestionEngine.normalize(name);
    if (k.isEmpty || k.length > 100 || RegExp(r'^\.+$').hasMatch(k)) return null;
    return Uri.encodeComponent(k);
  }

  /// Fills in what the person did not type from what they used last time.
  /// A typed amount or unit always wins. With an amount but no unit, a
  /// remembered hali or dozen gives way to pieces ("৫ ডিম" = 5 eggs).
  static ProductDraft apply(
    ProductDraft draft,
    Map<String, RememberedItem> memory, {
    required bool hadQuantity,
    required bool hadUnit,
  }) {
    final k = key(draft.name);
    final m = k == null ? null : memory[k];
    if (m == null) return draft;
    var quantity = draft.quantity, unit = draft.unit;
    // A remembered "pcs" (often saved before Kinbo knew the item) gives way
    // to the item's usual unit: আদা, পেঁয়াজ, রসুন are bought by the kg.
    final usual = QuickParser.unitFor(draft.name);
    final rememberedUnit = m.unit == 'pcs' && usual != 'pcs' ? usual : m.unit;
    if (!hadQuantity && !hadUnit) {
      quantity = m.quantity;
      unit = rememberedUnit;
    } else if (!hadUnit) {
      unit = QuickParser.countUnits.contains(rememberedUnit) ? 'pcs' : rememberedUnit;
    }
    return ProductDraft(
      name: draft.name,
      quantity: quantity,
      unit: unit,
      categoryId: draft.categoryId == 'other' ? m.categoryId : draft.categoryId,
      estimatedPrice: draft.estimatedPrice ?? m.priceFor(quantity, unit),
      note: draft.note,
      brand: draft.brand,
      barcode: draft.barcode,
      iconKey: draft.iconKey ?? m.iconKey,
    );
  }

  /// For drafts whose origin is unknown (voice, suggestion chips): an amount
  /// of 1 and the usual unit count as "not typed".
  static ProductDraft applyLoose(ProductDraft draft, Map<String, RememberedItem> memory) => apply(
        draft,
        memory,
        hadQuantity: draft.quantity != 1,
        hadUnit: draft.unit != QuickParser.unitFor(draft.name, quantityGiven: draft.quantity != 1),
      );

  /// Names that start with what was typed, most used first, then built-in
  /// names; at most [limit], none already waiting on the list.
  static List<String> complete(
    String typed,
    Map<String, RememberedItem> memory,
    Iterable<String> builtIn, {
    Iterable<String> onList = const [],
    int limit = 6,
  }) {
    final q = SuggestionEngine.normalize(typed);
    if (q.isEmpty) return const [];
    bool matches(String name) {
      final n = SuggestionEngine.normalize(name);
      return n != q && (n.startsWith(q) || n.split(' ').any((w) => w.startsWith(q)));
    }

    final waiting = {for (final n in onList) SuggestionEngine.normalize(n)};
    final seen = <String>{...waiting};
    final out = <String>[];
    final remembered = memory.values.toList()
      ..sort((a, b) {
        final byUses = b.uses.compareTo(a.uses);
        return byUses != 0 ? byUses : (b.updatedAt ?? DateTime(0)).compareTo(a.updatedAt ?? DateTime(0));
      });
    for (final name in [for (final m in remembered) m.name, ...builtIn]) {
      if (out.length >= limit) break;
      if (name.trim().isEmpty || !matches(name)) continue;
      if (seen.add(SuggestionEngine.normalize(name))) out.add(name.trim());
    }
    return out;
  }

  /// A brand as typed: trimmed, single spaces, at most 40 characters.
  /// Null when empty.
  static String? cleanBrand(String? raw) {
    final b = (raw ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    if (b.isEmpty) return null;
    return b.length <= 40 ? b : b.substring(0, 40);
  }

  /// Brands to suggest for [itemName] while [typed] is being written: this
  /// item's own brands first (last used first), then brands used for other
  /// items. Empty [typed] gives only this item's brands. At most [limit].
  static List<String> brandSuggestions(
    String typed,
    String itemName,
    Map<String, RememberedItem> memory, {
    int limit = 6,
  }) {
    final q = typed.trim().toLowerCase();
    final k = key(itemName);
    final own = k == null ? const <String>[] : (memory[k]?.brandsRecentFirst ?? const <String>[]);
    final others = <String>[];
    if (q.isNotEmpty) {
      final rest = memory.entries.where((e) => e.key != k).map((e) => e.value).toList()
        ..sort((a, b) => b.uses.compareTo(a.uses));
      for (final m in rest) {
        others.addAll(m.brandsRecentFirst);
      }
    }
    bool matches(String b) {
      final n = b.toLowerCase();
      return n != q && (q.isEmpty || n.startsWith(q) || n.split(' ').any((w) => w.startsWith(q)));
    }

    final seen = <String>{};
    final out = <String>[];
    for (final b in [...own, ...others]) {
      if (out.length >= limit) break;
      if (matches(b) && seen.add(b.toLowerCase())) out.add(b);
    }
    return out;
  }
}
