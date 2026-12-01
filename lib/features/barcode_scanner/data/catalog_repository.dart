import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../firebase/firebase_providers.dart';
import '../../../core/utils/safe_parse.dart';

/// A product that someone has named for a barcode. Shared by all users, so
/// Bangladeshi products get known as people scan them.
class CatalogItem {
  const CatalogItem({required this.barcode, required this.name, required this.categoryId, required this.unit});
  final String barcode;
  final String name;
  final String categoryId;
  final String unit;
}

class CatalogRepository {
  CatalogRepository(this._db);
  final FirebaseFirestore _db;

  static final _validCode = RegExp(r'^[A-Za-z0-9-]{4,64}$');

  /// Barcodes are used as document ids; anything unusual is not stored.
  static bool isStorable(String code) => _validCode.hasMatch(code);

  Future<CatalogItem?> lookup(String code, {String? uid}) async {
    if (!isStorable(code)) return null;
    try {
      // A personal correction wins over the shared entry.
      final mine = uid == null ? null : await _mine(uid, code).get();
      final shared = mine != null && mine.exists ? mine : await _db.collection('catalog').doc(code).get();
      final d = shared.data();
      if (!shared.exists || d == null) return null;
      return CatalogItem(
        barcode: code,
        name: str(d['name'], ''),
        categoryId: str(d['categoryId'], 'other'),
        unit: str(d['defaultUnit'], 'pcs'),
      );
    } on FirebaseException {
      // Offline and not cached, or not allowed: treat as unknown.
      return null;
    }
  }

  /// Adds a new barcode. The rules allow creating, not overwriting, so the
  /// first name given wins; a failure here does not block adding the item.
  Future<void> save(String code, {required String name, required String categoryId, required String unit, required String uid}) async {
    if (!isStorable(code)) return;
    try {
      await _db.collection('catalog').doc(code).set({
        'name': name.trim(),
        'categoryId': categoryId,
        'defaultUnit': unit,
        'createdBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });
    } on FirebaseException {
      // Someone named it first, or offline: fine.
    }
  }

  DocumentReference<Map<String, dynamic>> _mine(String uid, String code) =>
      _db.collection('users').doc(uid).collection('catalog').doc(code);

  /// Fixes a wrong name for a barcode. Everyone keeps a private correction
  /// (users/{uid}/catalog, used first by [lookup]); the person who first named
  /// the barcode also fixes the shared entry, which the rules allow only them.
  Future<void> correct(String code, {required String name, required String categoryId, required String unit, required String uid}) async {
    if (!isStorable(code) || name.trim().isEmpty) return;
    final data = {'name': name.trim(), 'categoryId': categoryId, 'defaultUnit': unit};
    try {
      await _mine(uid, code).set(data);
    } on FirebaseException {
      // Offline: the cached write syncs later.
    }
    try {
      final ref = _db.collection('catalog').doc(code);
      final doc = await ref.get();
      if (doc.exists && doc.data()?['createdBy'] == uid) await ref.update(data);
    } on FirebaseException {
      // Not the creator, or offline: the private correction is enough.
    }
  }
}

final catalogRepositoryProvider
 = Provider<CatalogRepository>((ref) => CatalogRepository(ref.watch(firestoreProvider)));
