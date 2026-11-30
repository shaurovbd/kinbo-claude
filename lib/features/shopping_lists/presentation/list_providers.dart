import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../firebase/firebase_providers.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../data/firestore_list_repository.dart';
import '../domain/list_repository.dart';
import '../domain/models.dart';

final listRepositoryProvider = Provider<ListRepository>((ref) => FirestoreListRepository(ref.watch(firestoreProvider)));

/// All lists the user belongs to, newest activity first.
final myListsProvider = StreamProvider<List<ShoppingList>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(listRepositoryProvider).watchMyLists(user.uid);
});

final activeListsProvider = Provider<AsyncValue<List<ShoppingList>>>(
  (ref) => ref.watch(myListsProvider).whenData((l) => l.where((x) => !x.archived).toList()),
);

/// One list, taken from the user's lists query: no extra document listener
/// (saves reads) and it disappears as soon as the user leaves or is removed.
final listProvider = Provider.family<AsyncValue<ShoppingList?>, String>((ref, id) {
  return ref.watch(myListsProvider).whenData((lists) {
    for (final l in lists) {
      if (l.id == id) return l;
    }
    return null;
  });
});

final productsProvider = StreamProvider.family<List<Product>, String>(
  (ref, id) => ref.watch(listRepositoryProvider).watchProducts(id),
);

final activitiesProvider = StreamProvider<List<Activity>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(listRepositoryProvider).watchActivities(user.uid);
});

final thisMonthStatsProvider = StreamProvider<MonthlyStats>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(listRepositoryProvider).watchMonthlyStats(user.uid, DateTime.now());
});
