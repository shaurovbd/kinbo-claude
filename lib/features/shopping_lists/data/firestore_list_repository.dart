import 'package:cloud_firestore/cloud_firestore.dart';

import '../../../core/utils/formatters.dart';
import '../../../firebase/firebase_providers.dart';
import '../../authentication/domain/app_user.dart';
import '../domain/list_repository.dart';
import '../domain/item_memory.dart';
import '../domain/models.dart';
import 'item_memory_repository.dart';

/// Firestore implementation for the Spark plan: every multi-document change
/// goes out as one WriteBatch (all or nothing), and the security rules check
/// who may write what. See "সার্ভার ছাড়া লেখা" in the Phase 1 document.
class FirestoreListRepository implements ListRepository {
  FirestoreListRepository(this._db, {this.rememberItems = true});

  /// Off when the person turned smart suggestions off: nothing is learned.
  final bool rememberItems;

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _lists => _db.collection(Paths.lists);
  DocumentReference<Map<String, dynamic>> _list(String id) => _lists.doc(id);
  CollectionReference<Map<String, dynamic>> _products(String listId) => _list(listId).collection(Paths.products);

  // ---------------------------------------------------------------- reads

  @override
  Stream<List<ShoppingList>> watchMyLists(String uid) => _lists
      .where('memberIds', arrayContains: uid)
      .orderBy('updatedAt', descending: true)
      .snapshots(includeMetadataChanges: true)
      .map((s) => s.docs.map(ShoppingList.fromDoc).toList());

  @override
  Stream<Set<String>> watchHiddenLists(String uid) => _db.collection(Paths.users).doc(uid).snapshots().map((d) {
        final raw = d.data()?['hiddenLists'];
        return raw is List ? {for (final v in raw) if (v is String) v} : <String>{};
      });

  @override
  Future<void> setHiddenForMe(String listId, String uid, bool hidden) => _db.collection(Paths.users).doc(uid).set({
        'hiddenLists': hidden ? FieldValue.arrayUnion([listId]) : FieldValue.arrayRemove([listId]),
      }, SetOptions(merge: true));

  @override
  Future<void> requestIcon(String name, AppUser user) => _db.collection(Paths.iconRequests).add({
        'name': _clip(name.trim(), 100),
        'uid': user.uid,
        'createdAt': FieldValue.serverTimestamp(),
      });

  @override
  Future<void> setMyPhoto(ShoppingList list, String uid, String? photoUrl) =>
      _lists.doc(list.id).update({'memberPhotos.$uid': photoUrl ?? FieldValue.delete()});

  @override
  Stream<List<Product>> watchProducts(String listId, {bool cacheOnly = false}) => _products(listId)
      .orderBy('sortOrder')
      .snapshots(includeMetadataChanges: true, source: cacheOnly ? ListenSource.cache : ListenSource.defaultSource)
      .map((s) => s.docs.map(Product.fromDoc).toList());

  @override
  Stream<List<Activity>> watchActivities(String uid, {int limit = 30}) => _db
      .collectionGroup(Paths.activities)
      .where('memberIds', arrayContains: uid)
      .orderBy('createdAt', descending: true)
      .limit(limit)
      .snapshots()
      .map((s) => s.docs.map(Activity.fromDoc).toList());

  // ---------------------------------------------------------------- helpers

  Map<String, dynamic> _touch(AppUser user) => {
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedBy': user.uid,
      };

  /// Writes an activity entry on its own, after the real change, best effort.
  /// It is deliberately not in the change's WriteBatch: the rules require
  /// memberIds to match the list, and if someone joined or left while this
  /// phone was offline, a rejected entry must not roll back the purchase.
  void _logActivity(
    ShoppingList list,
    AppUser user,
    String type, {
    String productName = '',
    List<String>? memberIds,
    String? listName,
  }) {
    final ref = _list(list.id).collection(Paths.activities).doc();
    ref.set({
      'type': type,
      'actorId': user.uid,
      'actorName': _clip(user.displayName, 80),
      'productName': _clip(productName, 100),
      'listId': list.id,
      'listName': _clip(listName ?? list.name, 80),
      'memberIds': memberIds ?? list.memberIds,
      'createdAt': FieldValue.serverTimestamp(),
      // Firestore TTL policy on this field removes the entry after 90 days.
      'expireAt': Timestamp.fromDate(DateTime.now().add(const Duration(days: 90))),
    }).catchError((Object _) {});
  }

  /// Firestore rules may read at most 20 documents for a whole batch. Creating
  /// or editing an item reads its list up to twice, deleting one reads it
  /// once, so big writes go out in several batches of these sizes.
  static const _itemsPerBatch = 8;
  static const deletesPerBatch = 15;

  /// [first] (which may hold the list itself) and then the items, at most
  /// [_itemsPerBatch] items per batch. Batches are sent in order.
  List<WriteBatch> _itemBatches(WriteBatch first, DocumentReference<Map<String, dynamic>> list, List<Map<String, dynamic>> items) {
    final batches = [first];
    var inBatch = 0;
    for (final item in items) {
      if (inBatch == _itemsPerBatch) {
        batches.add(_db.batch());
        inBatch = 0;
      }
      batches.last.set(list.collection(Paths.products).doc(), item);
      inBatch++;
    }
    return batches;
  }

  /// Remembers how much of [draft] was added, in the same batch.
  void _rememberAdded(WriteBatch batch, AppUser user, ProductDraft draft) {
    final key = rememberItems ? ItemMemory.key(draft.name) : null;
    if (key == null) return;
    batch.set(
      ItemMemoryRepository.ref(_db, user.uid, key),
      {
        'name': _clip(draft.name.trim(), 100),
        'quantity': draft.quantity,
        'unit': draft.unit,
        'categoryId': draft.categoryId,
        if (draft.iconKey != null) 'iconKey': draft.iconKey,
        if (draft.brand != null) ...{
          'brand': draft.brand,
          'brands': FieldValue.arrayUnion([draft.brand]),
        },
        'uses': FieldValue.increment(1),
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  /// Remembers what was paid, in the same batch.
  void _rememberPrice(WriteBatch batch, AppUser user, String name, num price, num quantity, String unit) {
    final key = rememberItems && price > 0 ? ItemMemory.key(name) : null;
    if (key == null) return;
    batch.set(
      ItemMemoryRepository.ref(_db, user.uid, key),
      {
        'name': _clip(name.trim(), 100),
        'lastPrice': price,
        'priceQuantity': quantity,
        'priceUnit': unit,
        'updatedAt': FieldValue.serverTimestamp(),
      },
      SetOptions(merge: true),
    );
  }

  static String _clip(String v, int max) => v.length <= max ? v : v.substring(0, max);

  /// Commits [batch], then logs the activity separately.
  Future<void> _commitThenLog(WriteBatch batch, void Function() log) {
    final done = batch.commit();
    log();
    return done;
  }

  DocumentReference<Map<String, dynamic>> _expenseRef(String listId, String productId) =>
      _db.collection(Paths.expenses).doc('${listId}_$productId');

  /// [month] is a "YYYY-MM" key; see [Product.purchaseMonthKey].
  DocumentReference<Map<String, dynamic>> _statsRef(String uid, String month) =>
      _db.collection(Paths.users).doc(uid).collection(Paths.monthlyStats).doc(month);

  // ---------------------------------------------------------------- lists

  @override
  String createList(String name, AppUser user, {Future<void> Function(Object error)? onError}) {
    final ref = _lists.doc();
    final batch = _db.batch();
    batch.set(ref, {
      'name': name.trim(),
      'ownerId': user.uid,
      'memberIds': [user.uid],
      'roles': {user.uid: 'owner'},
      'memberNames': {user.uid: user.displayName},
      'status': 'active',
      'estimatedTotal': 0,
      'actualTotal': 0,
      'itemCount': 0,
      'purchasedCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      ..._touch(user),
    });
    final created = ShoppingList(
      id: ref.id,
      name: name.trim(),
      ownerId: user.uid,
      memberIds: [user.uid],
      roles: {user.uid: ListRole.owner},
      memberNames: {user.uid: user.displayName},
      archived: false,
      estimatedTotal: 0,
      actualTotal: 0,
      itemCount: 0,
      purchasedCount: 0,
    );
    batch.commit().catchError((Object e) async {
      await onError?.call(e);
    });
    _logActivity(created, user, 'created_list');
    return ref.id;
  }

  @override
  String createListWithItems(String name, List<ProductDraft> items, AppUser user,
      {Future<void> Function(Object error)? onError}) {
    // A batch holds at most 500 writes; templates are far smaller.
    final shown = items.take(480).toList();
    final ref = _lists.doc();
    final estimated = shown.fold<num>(0, (total, d) => total + (d.estimatedPrice ?? 0));
    final batch = _db.batch();
    batch.set(ref, {
      'name': name.trim(),
      'ownerId': user.uid,
      'memberIds': [user.uid],
      'roles': {user.uid: 'owner'},
      'memberNames': {user.uid: user.displayName},
      'status': 'active',
      'estimatedTotal': estimated,
      'actualTotal': 0,
      'itemCount': shown.length,
      'purchasedCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      ..._touch(user),
    });
    // Keeps the template's order: sortOrder grows by one per item.
    final first = DateTime.now().millisecondsSinceEpoch;
    final batches = _itemBatches(batch, ref, [
      for (final (i, d) in shown.indexed)
        {
          'name': d.name.trim(),
          'nameLower': d.name.trim().toLowerCase(),
          'quantity': d.quantity,
          'unit': d.unit,
          'categoryId': d.categoryId,
          'estimatedPrice': d.estimatedPrice,
          'note': d.note,
          if (d.brand != null) 'brand': d.brand,
          if (d.iconKey != null) 'iconKey': d.iconKey,
          'isPurchased': false,
          'addedBy': user.uid,
          'addedByName': user.displayName,
          'addedAt': FieldValue.serverTimestamp(),
          'sortOrder': first + i,
          'updatedAt': FieldValue.serverTimestamp(),
        },
    ]);
    Future.wait([for (final b in batches) b.commit()]).catchError((Object e) async {
      await onError?.call(e);
      return const <void>[];
    });
    _logActivity(
      ShoppingList(
        id: ref.id,
        name: name.trim(),
        ownerId: user.uid,
        memberIds: [user.uid],
        roles: {user.uid: ListRole.owner},
        memberNames: {user.uid: user.displayName},
        archived: false,
        estimatedTotal: estimated,
        actualTotal: 0,
        itemCount: shown.length,
        purchasedCount: 0,
      ),
      user,
      'created_list',
    );
    return ref.id;
  }

  @override
  Future<void> renameList(ShoppingList list, String name, AppUser user) =>
      _list(list.id).update({'name': name.trim(), ..._touch(user)});

  @override
  Future<void> setArchived(ShoppingList list, bool archived, AppUser user) =>
      _list(list.id).update({'status': archived ? 'archived' : 'active', ..._touch(user)});

  @override
  Future<void> deleteList(ShoppingList list) async {
    // Activity entries may only be read with a memberIds filter (security
    // rules check that every result belongs to the reader).
    final queries = <Query<Map<String, dynamic>>>[
      _products(list.id),
      _list(list.id).collection(Paths.activities).where('memberIds', arrayContains: list.ownerId),
    ];
    for (final query in queries) {
      while (true) {
        final snap = await query.limit(deletesPerBatch).get();
        if (snap.docs.isEmpty) break;
        final batch = _db.batch();
        for (final d in snap.docs) {
          batch.delete(d.reference);
        }
        await batch.commit();
        if (snap.docs.length < deletesPerBatch) break;
      }
    }
    await _list(list.id).delete();
  }

  @override
  Future<String> duplicateList(ShoppingList list, String newName, AppUser user) async {
    final products = await _products(list.id).orderBy('sortOrder').get();
    final ref = _lists.doc();
    final items = products.docs.map(Product.fromDoc).toList();
    final estimated = items.fold<num>(0, (total, p) => total + (p.estimatedPrice ?? 0));
    final batch = _db.batch();
    batch.set(ref, {
      'name': newName.trim(),
      'ownerId': user.uid,
      'memberIds': [user.uid],
      'roles': {user.uid: 'owner'},
      'memberNames': {user.uid: user.displayName},
      'status': 'active',
      'estimatedTotal': estimated,
      'actualTotal': 0,
      'itemCount': items.length,
      'purchasedCount': 0,
      'createdAt': FieldValue.serverTimestamp(),
      ..._touch(user),
    });
    final batches = _itemBatches(batch, ref, [
      for (final p in items)
        {
          'name': p.name,
          'nameLower': p.name.toLowerCase(),
          'quantity': p.quantity,
          'unit': p.unit,
          'categoryId': p.categoryId,
          'estimatedPrice': p.estimatedPrice,
          'note': p.note,
          if (p.brand != null) 'brand': p.brand,
          if (p.iconKey != null) 'iconKey': p.iconKey,
          'isPurchased': false,
          'addedBy': user.uid,
          'addedByName': user.displayName,
          'addedAt': FieldValue.serverTimestamp(),
          'sortOrder': p.sortOrder,
          'updatedAt': FieldValue.serverTimestamp(),
        },
    ]);
    await Future.wait([for (final b in batches) b.commit()]);
    return ref.id;
  }

  // ---------------------------------------------------------------- products

  @override
  Future<void> addProduct(ShoppingList list, ProductDraft draft, AppUser user) {
    final ref = _products(list.id).doc();
    final batch = _db.batch();
    batch.set(ref, {
      'name': draft.name.trim(),
      'nameLower': draft.name.trim().toLowerCase(),
      'quantity': draft.quantity,
      'unit': draft.unit,
      'categoryId': draft.categoryId,
      'estimatedPrice': draft.estimatedPrice,
      'note': draft.note,
      if (draft.brand != null) 'brand': draft.brand,
      if (draft.barcode != null) 'barcode': draft.barcode,
      if (draft.iconKey != null) 'iconKey': draft.iconKey,
      'isPurchased': false,
      'addedBy': user.uid,
      'addedByName': user.displayName,
      'addedAt': FieldValue.serverTimestamp(),
      'sortOrder': DateTime.now().millisecondsSinceEpoch,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    batch.update(_list(list.id), {
      'itemCount': FieldValue.increment(1),
      'estimatedTotal': FieldValue.increment(draft.estimatedPrice ?? 0),
      ..._touch(user),
    });
    _rememberAdded(batch, user, draft);
    return _commitThenLog(batch, () => _logActivity(list, user, 'added', productName: draft.name.trim()));
  }

  @override
  Future<void> addProducts(ShoppingList list, List<ProductDraft> drafts, AppUser user) async {
    if (drafts.isEmpty) return;
    // Each batch also updates the list's counters for its own items.
    final first = DateTime.now().millisecondsSinceEpoch;
    final commits = <Future<void>>[];
    for (var start = 0; start < drafts.length; start += _itemsPerBatch) {
      final chunk = drafts.skip(start).take(_itemsPerBatch).toList();
      final batch = _db.batch();
      for (final (i, d) in chunk.indexed) {
        batch.set(_products(list.id).doc(), {
          'name': d.name.trim(),
          'nameLower': d.name.trim().toLowerCase(),
          'quantity': d.quantity,
          'unit': d.unit,
          'categoryId': d.categoryId,
          'estimatedPrice': d.estimatedPrice,
          'note': d.note,
          if (d.brand != null) 'brand': d.brand,
          if (d.iconKey != null) 'iconKey': d.iconKey,
          'isPurchased': false,
          'addedBy': user.uid,
          'addedByName': user.displayName,
          'addedAt': FieldValue.serverTimestamp(),
          'sortOrder': first + start + i,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      batch.update(_list(list.id), {
        'itemCount': FieldValue.increment(chunk.length),
        'estimatedTotal': FieldValue.increment(chunk.fold<num>(0, (total, d) => total + (d.estimatedPrice ?? 0))),
        ..._touch(user),
      });
      commits.add(batch.commit());
    }
    await Future.wait(commits);
    _logActivity(list, user, 'added', productName: drafts.length == 1 ? drafts.single.name.trim() : '${drafts.first.name.trim()} +${drafts.length - 1}');
  }

  @override
  Future<void> updateProduct(ShoppingList list, Product product, ProductDraft draft, AppUser user, {num? actualPrice}) {
    // The expense record and monthly stats belong to the buyer, so only the
    // buyer may change what a bought item cost or where it is counted.
    final isBuyer = product.purchasedBy == user.uid;
    if (product.isPurchased && !isBuyer) {
      actualPrice = product.actualPrice;
      draft = ProductDraft(
        name: draft.name,
        quantity: draft.quantity,
        unit: draft.unit,
        categoryId: product.categoryId,
        estimatedPrice: product.estimatedPrice,
        note: draft.note,
        brand: draft.brand,
        iconKey: draft.iconKey,
      );
    }
    final batch = _db.batch();
    batch.update(_products(list.id).doc(product.id), {
      'name': draft.name.trim(),
      'nameLower': draft.name.trim().toLowerCase(),
      'quantity': draft.quantity,
      'unit': draft.unit,
      'categoryId': draft.categoryId,
      'estimatedPrice': draft.estimatedPrice,
      'note': draft.note,
      'brand': draft.brand,
      if (draft.iconKey != null) 'iconKey': draft.iconKey,
      if (product.isPurchased) 'actualPrice': actualPrice,
      'updatedAt': FieldValue.serverTimestamp(),
    });
    final memoryKey = rememberItems ? ItemMemory.key(draft.name) : null;
    final newIcon = draft.iconKey != null && draft.iconKey != product.iconKey;
    final newBrand = draft.brand != null && draft.brand != product.brand;
    if ((newIcon || newBrand) && memoryKey != null) {
      // Next time this person adds the item, it gets the same picture, and
      // the brand is suggested.
      batch.set(
        ItemMemoryRepository.ref(_db, user.uid, memoryKey),
        {
          'name': _clip(draft.name.trim(), 100),
          if (newIcon) 'iconKey': draft.iconKey,
          if (newBrand) ...{
            // So an item remembered first here does not fall back to "1 pcs".
            'quantity': draft.quantity,
            'unit': draft.unit,
            'categoryId': draft.categoryId,
            'brand': draft.brand,
            'brands': FieldValue.arrayUnion([draft.brand]),
          },
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    }
    final estDelta = (draft.estimatedPrice ?? 0) - (product.estimatedPrice ?? 0);
    final listChanges = <String, dynamic>{
      'estimatedTotal': FieldValue.increment(estDelta),
      'updatedAt': FieldValue.serverTimestamp(),
    };
    if (product.isPurchased && isBuyer) {
      final oldPrice = product.effectivePrice;
      final newPrice = actualPrice ?? draft.estimatedPrice ?? 0;
      final changedCategory = draft.categoryId != product.categoryId;
      if (newPrice != oldPrice || changedCategory) {
        final month = product.purchaseMonthKey(DateTime.now());
        listChanges['actualTotal'] = FieldValue.increment(newPrice - oldPrice);
        batch.update(_expenseRef(list.id, product.id), {'amount': newPrice, 'categoryId': draft.categoryId, 'productName': draft.name.trim()});
        final byCategory = <String, dynamic>{
          if (changedCategory) ...{
            product.categoryId: FieldValue.increment(-oldPrice),
            draft.categoryId: FieldValue.increment(newPrice),
          } else
            draft.categoryId: FieldValue.increment(newPrice - oldPrice),
        };
        batch.set(
          _statsRef(user.uid, month),
          {'totalSpent': FieldValue.increment(newPrice - oldPrice), 'byCategory': byCategory},
          SetOptions(merge: true),
        );
        _rememberPrice(batch, user, draft.name, newPrice, draft.quantity, draft.unit);
      }
    }
    batch.update(_list(list.id), listChanges);
    return batch.commit();
  }

  @override
  Future<void> setPurchased(ShoppingList list, Product product, bool purchased, AppUser user) {
    if (purchased == product.isPurchased) return Future.value();
    final batch = _db.batch();
    final productRef = _products(list.id).doc(product.id);
    final now = DateTime.now();

    if (purchased) {
      final price = product.effectivePrice;
      // The month is decided on this phone now and stored, so undo, edit and
      // remove adjust the same month even if the sync happens next month.
      final month = monthKey(now);
      batch.update(productRef, {
        'isPurchased': true,
        'purchaseMonth': month,
        'purchasedBy': user.uid,
        'purchasedByName': user.displayName,
        'purchasedAt': FieldValue.serverTimestamp(),
        'actualPrice': price,
        // Found after all.
        if (product.notFound) ...{'notFoundBy': FieldValue.delete(), 'notFoundByName': FieldValue.delete()},
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.update(_list(list.id), {
        'purchasedCount': FieldValue.increment(1),
        'actualTotal': FieldValue.increment(price),
        ..._touch(user),
      });
      batch.set(_expenseRef(list.id, product.id), {
        'listId': list.id,
        'productId': product.id,
        'productName': product.name,
        'listName': list.name,
        'payerId': user.uid,
        'amount': price,
        'categoryId': product.categoryId,
        'month': month,
        'purchasedAt': FieldValue.serverTimestamp(),
      });
      batch.set(
        _statsRef(user.uid, month),
        {
          'totalSpent': FieldValue.increment(price),
          'byCategory': {product.categoryId: FieldValue.increment(price)},
          'purchaseCount': FieldValue.increment(1),
        },
        SetOptions(merge: true),
      );
      _rememberPrice(batch, user, product.name, price, product.quantity, product.unit);
    } else {
      // Undo is only allowed for the buyer (the UI enforces it; rules too),
      // because the expense record and monthly stats belong to the buyer.
      final price = product.effectivePrice;
      final month = product.purchaseMonthKey(now);
      batch.update(productRef, {
        'isPurchased': false,
        'purchaseMonth': FieldValue.delete(),
        'purchasedBy': FieldValue.delete(),
        'purchasedByName': FieldValue.delete(),
        'purchasedAt': FieldValue.delete(),
        'actualPrice': FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
      batch.update(_list(list.id), {
        'purchasedCount': FieldValue.increment(-1),
        'actualTotal': FieldValue.increment(-price),
        ..._touch(user),
      });
      batch.delete(_expenseRef(list.id, product.id));
      batch.set(
        _statsRef(user.uid, month),
        {
          'totalSpent': FieldValue.increment(-price),
          'byCategory': {product.categoryId: FieldValue.increment(-price)},
          'purchaseCount': FieldValue.increment(-1),
        },
        SetOptions(merge: true),
      );
    }
    return _commitThenLog(batch, () => _logActivity(list, user, purchased ? 'bought' : 'unbought', productName: product.name));
  }

  @override
  Future<void> removeProduct(ShoppingList list, Product product, AppUser user) {
    final batch = _db.batch();
    batch.delete(_products(list.id).doc(product.id));
    final changes = <String, dynamic>{
      'itemCount': FieldValue.increment(-1),
      'estimatedTotal': FieldValue.increment(-(product.estimatedPrice ?? 0)),
      ..._touch(user),
    };
    if (product.isPurchased) {
      changes['purchasedCount'] = FieldValue.increment(-1);
      changes['actualTotal'] = FieldValue.increment(-product.effectivePrice);
      // Same ownership rule as undo: the buyer removes their own expense.
      if (product.purchasedBy == user.uid) {
        final month = product.purchaseMonthKey(DateTime.now());
        batch.delete(_expenseRef(list.id, product.id));
        batch.set(
          _statsRef(user.uid, month),
          {
            'totalSpent': FieldValue.increment(-product.effectivePrice),
            'byCategory': {product.categoryId: FieldValue.increment(-product.effectivePrice)},
            'purchaseCount': FieldValue.increment(-1),
          },
          SetOptions(merge: true),
        );
      }
    }
    batch.update(_list(list.id), changes);
    return _commitThenLog(batch, () => _logActivity(list, user, 'removed', productName: product.name));
  }

  @override
  Future<void> setShopping(ShoppingList list, AppUser user, bool shopping) => _list(list.id).update({
        'shoppingNow.${user.uid}': shopping ? FieldValue.serverTimestamp() : FieldValue.delete(),
      });

  @override
  Future<void> setNotFound(ShoppingList list, Product product, AppUser user, bool notFound) =>
      _products(list.id).doc(product.id).update({
        'notFoundBy': notFound ? user.uid : FieldValue.delete(),
        'notFoundByName': notFound ? user.displayName : FieldValue.delete(),
        'updatedAt': FieldValue.serverTimestamp(),
      });
}
