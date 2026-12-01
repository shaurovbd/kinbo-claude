import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../firebase/firebase_providers.dart';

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

  Future<CatalogItem?> lookup(String code) async {
    if (!isStorable(code)) return null;
    try {
      final doc = await _db.collection('catalog').doc(code).get();
      final d = doc.data();
      if (!doc.exists || d == null) return null;
      return CatalogItem(
        barcode: code,
        name: d['name'] as String? ?? '',
        categoryId: d['categoryId'] as String? ?? 'other',
        unit: d['defaultUnit'] as String? ?? 'pcs',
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
}

final catalogRepositoryProvider = Provider<CatalogRepository>((ref) => CatalogRepository(ref.watch(firestoreProvider)));
