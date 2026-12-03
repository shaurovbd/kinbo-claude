import '../../authentication/domain/app_user.dart';
import 'models.dart';

/// Everything the app does with lists, items, activity and monthly totals.
///
/// Write methods return the commit future. Firestore applies the change to
/// the local cache at once (so the UI updates offline); the future completes
/// only when the server confirms. Callers should not block the UI on it,
/// only listen for errors.
abstract interface class ListRepository {
  Stream<List<ShoppingList>> watchMyLists(String uid);
  /// With [cacheOnly], only what this phone has: used while a new list has
  /// not reached the server yet, which would refuse to list its items.
  Stream<List<Product>> watchProducts(String listId, {bool cacheOnly = false});
  Stream<List<Activity>> watchActivities(String uid, {int limit = 30});

  /// Returns the new list's id immediately (generated on the device).
  String createList(String name, AppUser user, {Future<void> Function(Object error)? onError});

  /// A new list with [items] in one write, e.g. from a ready-made list.
  /// Returns the new list's id immediately, like [createList].
  String createListWithItems(String name, List<ProductDraft> items, AppUser user,
      {Future<void> Function(Object error)? onError});
  Future<void> renameList(ShoppingList list, String name, AppUser user);
  Future<void> setArchived(ShoppingList list, bool archived, AppUser user);
  Future<void> deleteList(ShoppingList list);
  Future<String> duplicateList(ShoppingList list, String newName, AppUser user);

  Future<void> addProduct(ShoppingList list, ProductDraft draft, AppUser user);

  /// Several items at once (e.g. a recipe's ingredients), in batches.
  Future<void> addProducts(ShoppingList list, List<ProductDraft> drafts, AppUser user);

  /// Lists this person hid for themselves (users/{uid}.hiddenLists).
  Stream<Set<String>> watchHiddenLists(String uid);
  Future<void> setHiddenForMe(String listId, String uid, bool hidden);

  /// Asks Kinbo's makers for a picture for [name]: they read these requests
  /// in the Firebase console. Nobody can read them in the app.
  Future<void> requestIcon(String name, AppUser user);

  /// Shows the user's profile photo to the other members (null removes it).
  Future<void> setMyPhoto(ShoppingList list, String uid, String? photoUrl);
  Future<void> updateProduct(ShoppingList list, Product product, ProductDraft draft, AppUser user, {num? actualPrice});
  Future<void> setPurchased(ShoppingList list, Product product, bool purchased, AppUser user);
  Future<void> removeProduct(ShoppingList list, Product product, AppUser user);

  /// "I am at the market" for [list], or done.
  Future<void> setShopping(ShoppingList list, AppUser user, bool shopping);

  /// Marks an item as not found at the market, or clears the mark.
  Future<void> setNotFound(ShoppingList list, Product product, AppUser user, bool notFound);
}
