import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../firebase/firebase_providers.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../profile/data/privacy_repository.dart';
import '../../profile/presentation/privacy_providers.dart';
import '../data/firestore_list_repository.dart';
import '../data/item_memory_repository.dart';
import '../domain/item_memory.dart';
import '../domain/quick_parser.dart';
import '../domain/list_repository.dart';
import '../domain/models.dart';

final listRepositoryProvider = Provider<ListRepository>((ref) => FirestoreListRepository(
      ref.watch(firestoreProvider),
      rememberItems: ref.watch(settingsProvider.select((s) => s.smartSuggestions)),
    ));

/// What this person's items were last time (amount, unit, price), by
/// [ItemMemory.key]. Empty while smart suggestions are off.
final itemMemoryProvider = StreamProvider<Map<String, RememberedItem>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null || !ref.watch(settingsProvider.select((s) => s.smartSuggestions))) {
    return Stream.value(const {});
  }
  return ItemMemoryRepository(ref.watch(firestoreProvider)).watch(user.uid);
});

/// Fills in a remembered amount, unit, category and price for typed text.
List<ProductDraft> rememberedDrafts(WidgetRef ref, String text) {
  final memory = ref.read(itemMemoryProvider).valueOrNull ?? const <String, RememberedItem>{};
  return [
    for (final p in QuickParser.parseManyDetailed(text))
      ItemMemory.apply(p.draft, memory, hadQuantity: p.hadQuantity, hadUnit: p.hadUnit),
  ];
}

/// The same for drafts that came from voice or a suggestion chip.
ProductDraft rememberedDraft(WidgetRef ref, ProductDraft draft) =>
    ItemMemory.applyLoose(draft, ref.read(itemMemoryProvider).valueOrNull ?? const <String, RememberedItem>{});

/// All lists the user belongs to, newest activity first.
final myListsProvider = StreamProvider<List<ShoppingList>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(listRepositoryProvider).watchMyLists(user.uid);
});

/// Keeps the user's profile photo on each of their lists, so the other
/// members see it. Writes only when it differs; a refused write (rules not
/// yet published) is not retried until the app restarts.
/// When the person hides their photo (privacy settings) it is removed instead;
/// nothing is written until that choice has loaded.
final photoSyncProvider = Provider<void>((ref) {
  final choice = ref.watch(hidePhotoProvider);
  final hide = choice.valueOrNull ?? (choice.hasError ? false : null);
  if (hide == null) return;
  final tried = <String>{};
  ref.listen<AsyncValue<List<ShoppingList>>>(myListsProvider, (_, next) {
    final user = ref.read(currentUserProvider);
    final lists = next.valueOrNull;
    if (user == null || lists == null) return;
    final want = wantedListPhoto(user.photoUrl, hide: hide);
    for (final l in lists) {
      if (l.hasPendingWrites || l.memberPhotos[user.uid] == want) continue;
      if (!tried.add('${l.id}|$want')) continue;
      ref.read(listRepositoryProvider).setMyPhoto(l, user.uid, want).catchError((Object _) {});
    }
  }, fireImmediately: true);
});

/// Lists this person hid for themselves (others still see them).
final hiddenListsProvider = StreamProvider<Set<String>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return Stream.value(const {});
  return ref.watch(listRepositoryProvider).watchHiddenLists(user.uid);
});

/// Out of the way for this person: archived for everyone, or hidden by them.
bool isShelved(ShoppingList list, Set<String> hidden) => list.archived || hidden.contains(list.id);

final activeListsProvider = Provider<AsyncValue<List<ShoppingList>>>((ref) {
  final hidden = ref.watch(hiddenListsProvider).valueOrNull ?? const <String>{};
  return ref.watch(myListsProvider).whenData((l) => l.where((x) => !isShelved(x, hidden)).toList());
});

/// Items being removed by a swipe: hidden at once, deleted when the Undo
/// message goes away.
final removingItemsProvider = StateProvider.family<Set<String>, String>((ref, listId) => const {});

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

/// Lists seen saved on the server at least once while the app runs.
final _listsOnServerProvider = Provider<Set<String>>((ref) => <String>{});

/// True while the list was made on this phone and has not reached the server
/// yet. Once it has, an ordinary edit (which also has pending writes for a
/// moment) does not make it true again.
final listPendingProvider = Provider.family<bool, String>((ref, id) {
  final pending = ref.watch(listProvider(id).select((l) => l.valueOrNull?.hasPendingWrites ?? false));
  final onServer = ref.watch(_listsOnServerProvider);
  if (!pending) onServer.add(id);
  return pending && !onServer.contains(id);
});

/// The items of a list. A list that has not reached the server yet is read
/// from this phone only; the server would refuse until the list exists there.
/// When it arrives, this switches to the normal live listener.
final productsProvider = StreamProvider.family<List<Product>, String>(
  (ref, id) => ref.watch(listRepositoryProvider).watchProducts(id, cacheOnly: ref.watch(listPendingProvider(id))),
);

final activitiesProvider = StreamProvider<List<Activity>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return const Stream.empty();
  return ref.watch(listRepositoryProvider).watchActivities(user.uid);
});
