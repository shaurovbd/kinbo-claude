import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Firebase singletons behind providers, so tests can swap in fakes.
final firebaseAuthProvider = Provider<FirebaseAuth>((ref) => FirebaseAuth.instance);
final firestoreProvider = Provider<FirebaseFirestore>((ref) => FirebaseFirestore.instance);

/// Collection names in one place. See the schema in the Phase 1 document.
abstract final class Paths {
  static const users = 'users';
  static const lists = 'shoppingLists';
  static const products = 'products';
  static const activities = 'activities';
  static const expenses = 'expenses';
  static const monthlyStats = 'monthlyStats';
  static const invites = 'invites';
  static const itemMemory = 'itemMemory';
  static const iconRequests = 'iconRequests';
}
