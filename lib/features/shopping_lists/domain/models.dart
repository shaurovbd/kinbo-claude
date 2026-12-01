import 'package:cloud_firestore/cloud_firestore.dart';

enum ListRole { owner, editor, viewer }

ListRole? _role(Object? v) => switch (v) {
      'owner' => ListRole.owner,
      'editor' => ListRole.editor,
      'viewer' => ListRole.viewer,
      _ => null,
    };

num _num(Object? v) => v is num ? v : 0;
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
  });

  final String id;
  final String name;
  final String ownerId;
  final List<String> memberIds;
  final Map<String, ListRole> roles;
  final Map<String, String> memberNames;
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

  bool get isShared => memberIds.length > 1;
  double get progress => itemCount == 0 ? 0 : (purchasedCount / itemCount).clamp(0, 1).toDouble();
  ListRole? roleOf(String uid) => roles[uid];
  bool canEdit(String uid) => roleOf(uid) == ListRole.owner || roleOf(uid) == ListRole.editor;

  factory ShoppingList.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    final rawRoles = (d['roles'] as Map?) ?? const {};
    final rawNames = (d['memberNames'] as Map?) ?? const {};
    return ShoppingList(
      id: doc.id,
      name: d['name'] as String? ?? '',
      ownerId: d['ownerId'] as String? ?? '',
      memberIds: List<String>.from(d['memberIds'] as List? ?? const []),
      roles: {
        for (final e in rawRoles.entries)
          if (_role(e.value) != null) e.key as String: _role(e.value)!,
      },
      memberNames: {for (final e in rawNames.entries) e.key as String: '${e.value}'},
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
    );
  }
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
    this.purchasedBy,
    this.purchasedByName,
    this.purchasedAt,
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
  final String? purchasedBy;
  final String? purchasedByName;
  final DateTime? purchasedAt;
  final num sortOrder;
  final bool hasPendingWrites;

  /// What this item costs once bought: the actual price if entered, else the
  /// estimate, else 0.
  num get effectivePrice => actualPrice ?? estimatedPrice ?? 0;

  factory Product.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return Product(
      id: doc.id,
      name: d['name'] as String? ?? '',
      quantity: d['quantity'] is num ? d['quantity'] as num : 1,
      unit: d['unit'] as String? ?? 'pcs',
      categoryId: d['categoryId'] as String? ?? 'other',
      isPurchased: d['isPurchased'] == true,
      addedBy: d['addedBy'] as String? ?? '',
      addedByName: d['addedByName'] as String? ?? '',
      estimatedPrice: d['estimatedPrice'] as num?,
      actualPrice: d['actualPrice'] as num?,
      note: d['note'] as String?,
      purchasedBy: d['purchasedBy'] as String?,
      purchasedByName: d['purchasedByName'] as String?,
      purchasedAt: _date(d['purchasedAt']),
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
    this.barcode,
  });

  final String name;
  final num quantity;
  final String unit;
  final String categoryId;
  final num? estimatedPrice;
  final String? note;

  /// Set when the item was added by scanning.
  final String? barcode;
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
      type: d['type'] as String? ?? '',
      actorId: d['actorId'] as String? ?? '',
      actorName: d['actorName'] as String? ?? '',
      productName: d['productName'] as String? ?? '',
      listId: d['listId'] as String? ?? '',
      listName: d['listName'] as String? ?? '',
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
    final raw = (d['byCategory'] as Map?) ?? const {};
    return MonthlyStats(
      totalSpent: _num(d['totalSpent']),
      byCategory: {for (final e in raw.entries) e.key as String: _num(e.value)},
      purchaseCount: _num(d['purchaseCount']).toInt(),
    );
  }
}
