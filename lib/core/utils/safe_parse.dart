import 'package:cloud_firestore/cloud_firestore.dart';

/// Tolerant readers for Firestore fields. A document written by an older app
/// version, by hand, or by a buggy client must never crash a screen; a field
/// of the wrong type is treated as missing.
String str(Object? v, [String fallback = '']) => v is String ? v : fallback;
String? strOrNull(Object? v) => v is String ? v : null;
num numOr(Object? v, [num fallback = 0]) => v is num && v.isFinite ? v : fallback;
num? numOrNull(Object? v) => v is num && v.isFinite ? v : null;
int intOr(Object? v, [int fallback = 0]) => v is num && v.isFinite ? v.toInt() : fallback;
DateTime? dateOrNull(Object? v) => v is Timestamp ? v.toDate() : null;
List<String> strList(Object? v) => v is List ? [for (final e in v) if (e is String) e] : const [];
Map<String, Object?> strMap(Object? v) =>
    v is Map ? {for (final e in v.entries) if (e.key is String) e.key as String: e.value} : const {};
