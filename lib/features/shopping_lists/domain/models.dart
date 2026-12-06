import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/formatters.dart';
import '../../../core/utils/safe_parse.dart';

enum ListRole { owner, editor, viewer }

ListRole? _role(Object? v) => switch (v) {
      'owner' => ListRole.owner,
      'editor' => ListRole.editor,
      'viewer' => ListRole.viewer,
      _ => null,
    };

num _num(Object? v) => numOr(v);
DateTime? _date(Object? v) => v is Timestamp ? v.toDate() : null;

class ShoppingList {
  const ShoppingList({
    required this.id,
    required this.name,
    required this.ownerId,
    required this.memberIds,
    required this.roles,
    required this.memberNames,
    required this.archived,
    required this.estimatedTotal,
    required this.actualTotal,
    required this.itemCount,
    required this.purchasedCount,
    this.scheduledFor,
    this.updatedAt,
    this.hasPendingWrites = false,
    this.inviteEpoch = 0,
    this.hasLegacyJoinCode = false,
    this.memberPhotos = const {},
    this.shoppers = const {},
  });

  final String id;
  final String name;
  final String ownerId;
  final List<String> memberIds;
  final Map<String, ListRole> roles;
  final Map<String, String> memberNames;

  /// Profile photo links, each written by that member.
  final Map<String, String> memberPhotos;
  final bool archived;
  final num estimatedTotal;
  final num actualTotal;
  final int itemCount;
  final int purchasedCount;
  final DateTime? scheduledFor;
  final DateTime? updatedAt;

  /// True while a local change has not reached the server yet (offline).
  final bool hasPendingWrites;

  /// Invite codes work only while their epoch matches this number.
  final int inviteEpoch;

  /// Lists joined before the invite fix still carry the last code used.
  final bool hasLegacyJoinCode;

  /// Members who said "I am at the market", with when they said it.
  final Map<String, DateTime> shoppers;

  /// How long "at the market" lasts if nobody ends it.
  static const shoppingFor = Duration(hours: 3);

  /// Members at the market now, the earliest first.
  List<String> activeShoppers(DateTime now) {
    final active = shoppers.entries
        .where((e) => memberIds.contains(e.key) && now.difference(e.value) < shoppingFor)
        .toList()
      ..sort((a, b) => a.value.compareTo(b.value));
    return [for (final e in active) e.key];
  }

  bool get isShared => memberIds.length > 1;
  double get progress => itemCount == 0 ? 0 : (purchasedCount / itemCount).clamp(0, 1).toDouble();
  ListRole? roleOf(String uid) => roles[uid];
  String? photoOf(String? uid) => uid == null ? null : memberPhotos[uid];
  bool canEdit(String uid) => roleOf(uid) == ListRole.owner || roleOf(uid) == ListRole.editor;

  factory ShoppingList.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final rawRoles = strMap(d['roles']);
    final rawNames = strMap(d['memberNames']);
    return ShoppingList(
      id: doc.id,
      name: str(d['name'], ''),
      ownerId: str(d['ownerId'], ''),
      memberIds: strList(d['memberIds']),
      roles: {
        for (final e in rawRoles.entries)
          if (_role(e.value) != null) e.key: _role(e.value)!,
      },
      memberNames: {for (final e in rawNames.entries) e.key: str(e.value)},
      archived: d['status'] == 'archived',
      estimatedTotal: _num(d['estimatedTotal']),
      actualTotal: _num(d['actualTotal']),
      itemCount: _num(d['itemCount']).toInt(),
      purchasedCount: _num(d['purchasedCount']).toInt(),
      scheduledFor: _date(d['scheduledFor']),
      updatedAt: _date(d['updatedAt']),
      hasPendingWrites: doc.metadata.hasPendingWrites,
      inviteEpoch: _num(d['inviteEpoch']).toInt(),
      hasLegacyJoinCode: d.containsKey('joinCode'),
      memberPhotos: {
        for (final e in strMap(d['memberPhotos']).entries)
          if (e.value is String && (e.value as String).startsWith('https://')) e.key: e.value as String,
      },
      shoppers: {
        // A time not yet set by the server (just written offline) counts as now.
        for (final e in strMap(d['shoppingNow']).entries) e.key: _date(e.value) ?? DateTime.now(),
      },
    );
  }
}

/// What each member spent on a list's bought items, by user id. The given
/// [first] id (usually the current person) comes first if present, then the
/// rest from most to least. Items without a known buyer or price are skipped.
List<MapEntry<String, num>> spendingByMember(Iterable<Product> products, {String? first}) {
  final totals = <String, num>{};
  for (final p in products) {
    final buyer = p.purchasedBy;
    if (!p.isPurchased || buyer == null) continue;
    final price = p.effectivePrice;
    if (price <= 0) continue;
    totals[buyer] = (totals[buyer] ?? 0) + price;
  }
  return totals.entries.toList()
    ..sort((a, b) {
      if (a.key == first) return -1;
      if (b.key == first) return 1;
      return b.value.compareTo(a.value);
    });
}

class Product {
  const Product({
    required this.id,
    required this.name,
    required this.quantity,
    required this.unit,
    required this.categoryId,
    required this.isPurchased,
    required this.addedBy,
    required this.addedByName,
    this.estimatedPrice,
    this.actualPrice,
    this.note,
    this.brand,
    this.purchasedBy,
    this.purchasedByName,
    this.purchasedAt,
    this.purchaseMonth,
    this.barcode,
    this.iconKey,
    this.notFoundByName,
    this.sortOrder = 0,
    this.hasPendingWrites = false,
  });

  final String id;
  final String name;
  final num quantity;
  final String unit;
  final String categoryId;
  final bool isPurchased;
  final String addedBy;
  final String addedByName;
  final num? estimatedPrice;
  final num? actualPrice;
  final String? note;

  /// The brand the person wants, typed by them (e.g. "প্রাণ"), if any.
  final String? brand;
  final String? purchasedBy;
  final String? purchasedByName;
  final DateTime? purchasedAt;

  /// "YYYY-MM" the buyer's phone counted the purchase in (newer versions).
  final String? purchaseMonth;

  /// Set when the item was added by scanning.
  final String? barcode;

  /// A picture someone chose for this item (see ItemIcons), or "none".
  final String? iconKey;

  /// Who could not find this item at the market, if anyone.
  final String? notFoundByName;
  bool get notFound => notFoundByName != null;
  final num sortOrder;
  final bool hasPendingWrites;

  /// What this item costs once bought: the actual price if entered, else the
  /// estimate, else 0.
  num get effectivePrice => actualPrice ?? estimatedPrice ?? 0;

  /// The monthlyStats month this purchase was counted in.
  String purchaseMonthKey(DateTime now) => purchaseMonthFor(purchaseMonth, purchasedAt, now);

  factory Product.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Product(
      id: doc.id,
      name: str(d['name'], ''),
      quantity: d['quantity'] is num ? d['quantity'] as num : 1,
      unit: str(d['unit'], 'pcs'),
      categoryId: str(d['categoryId'], 'other'),
      isPurchased: d['isPurchased'] == true,
      addedBy: str(d['addedBy'], ''),
      addedByName: str(d['addedByName'], ''),
      estimatedPrice: numOrNull(d['estimatedPrice']),
      actualPrice: numOrNull(d['actualPrice']),
      note: strOrNull(d['note']),
      brand: strOrNull(d['brand']),
      purchasedBy: strOrNull(d['purchasedBy']),
      purchasedByName: strOrNull(d['purchasedByName']),
      purchasedAt: _date(d['purchasedAt']),
      purchaseMonth: strOrNull(d['purchaseMonth']),
      barcode: strOrNull(d['barcode']),
      iconKey: strOrNull(d['iconKey']),
      notFoundByName: strOrNull(d['notFoundByName']),
      sortOrder: _num(d['sortOrder']),
      hasPendingWrites: doc.metadata.hasPendingWrites,
    );
  }
}

/// What the user typed when adding an item, before it has an id.
class ProductDraft {
  const ProductDraft({
    required this.name,
    this.quantity = 1,
    this.unit = 'pcs',
    this.categoryId = 'other',
    this.estimatedPrice,
    this.note,
    this.brand,
    this.barcode,
    this.iconKey,
  });

  final String name;
  final num quantity;
  final String unit;
  final String categoryId;
  final num? estimatedPrice;
  final String? note;

  /// The wanted brand, or null for any.
  final String? brand;

  /// Set when the item was added by scanning.
  final String? barcode;

  /// A chosen picture (see ItemIcons), or null for the one its name finds.
  final String? iconKey;
}

class Activity {
  const Activity({
    required this.id,
    required this.type,
    required this.actorId,
    required this.actorName,
    required this.productName,
    required this.listId,
    required this.listName,
    this.createdAt,
  });

  final String id;
  final String type;
  final String actorId;
  final String actorName;
  final String productName;
  final String listId;
  final String listName;
  final DateTime? createdAt;

  factory Activity.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Activity(
      id: doc.id,
      type: str(d['type'], ''),
      actorId: str(d['actorId'], ''),
      actorName: str(d['actorName'], ''),
      productName: str(d['productName'], ''),
      listId: str(d['listId'], ''),
      listName: str(d['listName'], ''),
      createdAt: _date(d['createdAt']),
    );
  }
}

class MonthlyStats {
  const MonthlyStats({required this.totalSpent, required this.byCategory, required this.purchaseCount});

  final num totalSpent;
  final Map<String, num> byCategory;
  final int purchaseCount;

  static const empty = MonthlyStats(totalSpent: 0, byCategory: {}, purchaseCount: 0);

  factory MonthlyStats.fromMap(Map<String, dynamic>? d) {
    if (d == null) return empty;
    final raw = strMap(d['byCategory']);
    return MonthlyStats(
      totalSpent: _num(d['totalSpent']),
      byCategory: {for (final e in raw.entries) e.key: _num(e.value)},
      purchaseCount: _num(d['purchaseCount']).toInt(),
    );
  }
}

/// Which month a purchase was counted in.
///
/// Newer versions store [stored] ("YYYY-MM", the buyer's phone month at the
/// tap). Older purchases only have [purchasedAt] (server time at sync). A
/// stored month is trusted only when it is within one month of purchasedAt,
/// so a stale value left by an older app version on an item bought again
/// later is ignored.
String purchaseMonthFor(String? stored, DateTime? purchasedAt, DateTime now) {
  final valid = stored != null && RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(stored);
  if (purchasedAt == null) return valid ? stored : monthKey(now);
  final fromTime = monthKey(purchasedAt);
  if (!valid) return fromTime;
  int index(String k) => int.parse(k.substring(0, 4)) * 12 + int.parse(k.substring(5, 7));
  return (index(stored) - index(fromTime)).abs() <= 1 ? stored : fromTime;
}
