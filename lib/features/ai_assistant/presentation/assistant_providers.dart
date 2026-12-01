import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/locale_controller.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../../insights/presentation/insights_providers.dart';
import '../domain/suggestion_engine.dart';

final smartOnProvider = Provider<bool>((ref) => ref.watch(settingsProvider).smartSuggestions);

/// The user's purchases with names, for suggestions. Empty when smart
/// suggestions are off, so nothing is read.
final purchaseHistoryProvider = StreamProvider<List<PurchaseRecord>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null || !ref.watch(smartOnProvider)) return Stream.value(const []);
  return ref.watch(insightsRepositoryProvider).watchRecentPurchases(user.uid).map((items) => [
        for (final x in items)
          if (x.productName.trim().isNotEmpty && x.purchasedAt != null)
            PurchaseRecord(name: x.productName, categoryId: x.categoryId, date: x.purchasedAt!),
      ]);
});

/// Frequently bought items that are not waiting on [listNames].
List<ItemSuggestion> suggestionsFor(WidgetRef ref, Iterable<String> listNames) {
  if (!ref.watch(smartOnProvider)) return const [];
  final history = ref.watch(purchaseHistoryProvider).valueOrNull ?? const [];
  return SuggestionEngine.frequentItems(history, alreadyOnList: listNames, now: DateTime.now());
}
