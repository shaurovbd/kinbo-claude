import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/catalog.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../../core/widgets/state_views.dart';
import '../../authentication/domain/app_user.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../domain/models.dart';
import '../domain/quick_parser.dart';
import '../../ai_assistant/domain/suggestion_engine.dart';
import '../../ai_assistant/presentation/assistant_providers.dart';
import '../../barcode_scanner/data/catalog_repository.dart';
import '../../barcode_scanner/presentation/scan_screen.dart';
import '../../quick_input/presentation/voice_input_sheet.dart';
import 'list_providers.dart';
import 'item_icon.dart';
import 'list_widgets.dart';
import 'name_suggestions.dart';
import 'new_list_sheet.dart';
import 'paste_list_sheet.dart';
import 'product_editor.dart';

/// Show items under category headings (organised like a shop's aisles).
final groupByCategoryProvider = StateProvider<bool>((ref) => false);

final _categoryFilterProvider = StateProvider.autoDispose.family<String?, String>((ref, listId) => null);

class ListDetailScreen extends ConsumerWidget {
  const ListDetailScreen({super.key, required this.listId});

  final String listId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final listAsync = ref.watch(listProvider(listId));
    final user = ref.watch(currentUserProvider);

    return listAsync.when(
      loading: () => const Scaffold(body: LoadingView()),
      error: (e, _) => Scaffold(appBar: AppBar(), body: ErrorView(message: s.somethingWrong, error: e)),
      data: (list) {
        if (list == null || user == null) {
          return Scaffold(appBar: AppBar(), body: EmptyState(icon: Icons.search_off, title: s.somethingWrong));
        }
        final canEdit = list.canEdit(user.uid);
        return Scaffold(
          appBar: AppBar(
            title: Text(list.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => context.push('/lists/${list.id}/members'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  child: Row(children: [
                    if (list.isShared)
                      for (final id in list.memberIds.take(3))
                        Padding(padding: const EdgeInsets.only(left: 2), child: InitialAvatar(name: list.memberNames[id] ?? '?', photoUrl: list.photoOf(id), size: 26))
                    else
                      Icon(Icons.person_add_alt_1_outlined, semanticLabel: s.members),
                  ]),
                ),
              ),
              IconButton(
                tooltip: s.groupByCategory,
                isSelected: ref.watch(groupByCategoryProvider),
                icon: const Icon(Icons.category_outlined),
                selectedIcon: const Icon(Icons.category),
                onPressed: () => ref.read(groupByCategoryProvider.notifier).state = !ref.read(groupByCategoryProvider),
              ),
              if (canEdit)
                IconButton(
                  tooltip: s.addIngredients,
                  icon: const Icon(Icons.soup_kitchen_outlined),
                  onPressed: () async {
                    final items = await showRecipeIngredients(context);
                    if (items == null || items.isEmpty || !context.mounted) return;
                    fireAndReport(context, ref.read(listRepositoryProvider).addProducts(list, items, user), s.somethingWrong);
                    showMessage(context, s.addedCount(formatNumber(items.length, bengaliDigits: ref.read(bnDigitsProvider)), list.name));
                  },
                ),
              IconButton(icon: const Icon(Icons.more_vert), tooltip: s.rename, onPressed: () => showListActions(context, ref, list)),
            ],
          ),
          body: Column(children: [
            _Summary(list: list, user: user, canEdit: canEdit),
            Expanded(child: _ProductList(list: list, user: user, canEdit: canEdit)),
            if (canEdit) _AddBar(list: list, user: user),
          ]),
        );
      },
    );
  }
}

/// On a shared list, what each member spent: "You ৳300 · Rahim ৳200".
class _SpendingSplit extends ConsumerWidget {
  const _SpendingSplit({required this.list, required this.user, this.style});
  final ShoppingList list;
  final AppUser user;
  final TextStyle? style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final products = ref.watch(productsProvider(list.id)).valueOrNull ?? const <Product>[];
    final split = spendingByMember(products, first: user.uid);
    if (split.isEmpty) return const SizedBox.shrink();
    String name(String uid) {
      if (uid == user.uid) return s.youShort;
      final bought = products.where((p) => p.purchasedBy == uid).map((p) => p.purchasedByName).whereType<String>();
      final full = list.memberNames[uid] ?? (bought.isEmpty ? '?' : bought.first);
      final short = firstName(full);
      return short.isEmpty ? '?' : short;
    }

    final text = split.map((e) => '${name(e.key)} ${formatTaka(e.value, bengaliDigits: bn)}').join(' · ');
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Semantics(
        label: '${s.spendingSplit}: $text',
        excludeSemantics: true,
        child: Text(text, style: style, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.end),
      ),
    );
  }
}

class _Summary extends ConsumerWidget {
  const _Summary({required this.list, required this.user, required this.canEdit});
  final ShoppingList list;
  final AppUser user;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    return Material(
      color: scheme.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(
              child: Text(
                s.progress(formatNumber(list.purchasedCount, bengaliDigits: bn), formatNumber(list.itemCount, bengaliDigits: bn)),
                style: style,
              ),
            ),
            Text(
              '${s.estimated(formatTaka(list.estimatedTotal, bengaliDigits: bn))} · ${s.listSpent(list.isShared, formatTaka(list.actualTotal, bengaliDigits: bn))}',
              style: style,
            ),
          ]),
          if (list.isShared) _SpendingSplit(list: list, user: user, style: style),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(value: list.progress, minHeight: 6, backgroundColor: scheme.outlineVariant),
          ),
          if (list.isShared) _MarketBanner(list: list, user: user, canEdit: canEdit),
        ]),
      ),
    );
  }
}

class _ProductList extends ConsumerWidget {
  const _ProductList({required this.list, required this.user, required this.canEdit});

  final ShoppingList list;
  final AppUser user;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(settingsProvider).languageCode == 'bn';
    final products = ref.watch(productsProvider(list.id));
    final filter = ref.watch(_categoryFilterProvider(list.id));

    return products.when(
      // Keep showing the items (and the scroll position) while the listener
      // restarts; only the very first load shows a spinner.
      skipLoadingOnReload: true,
      loading: () => const LoadingView(),
      error: (e, _) => ErrorView(message: s.somethingWrong, error: e, retryLabel: s.retry, onRetry: () => ref.invalidate(productsProvider(list.id))),
      data: (loaded) {
        final removing = ref.watch(removingItemsProvider(list.id));
        final all = removing.isEmpty ? loaded : loaded.where((p) => !removing.contains(p.id)).toList();
        final suggestions = canEdit ? suggestionsFor(ref, all.where((p) => !p.isPurchased).map((p) => p.name)) : const <ItemSuggestion>[];
        final suggestionRow = suggestions.isEmpty ? null : _Suggestions(list: list, user: user, items: suggestions);
        if (all.isEmpty) {
          return ListView(padding: const EdgeInsets.fromLTRB(16, 8, 16, 24), children: [
            if (suggestionRow != null) suggestionRow,
            const SizedBox(height: 24),
            EmptyState(icon: Icons.add_shopping_cart, title: s.emptyListTitle, body: canEdit ? s.emptyListBody : null),
          ]);
        }
        final grouped = ref.watch(groupByCategoryProvider);
        final usedCategories = {for (final p in all) p.categoryId}.toList();
        final shown = filter == null ? all : all.where((p) => p.categoryId == filter).toList();
        final pending = shown.where((p) => !p.isPurchased).toList();
        final done = shown.where((p) => p.isPurchased).toList()
          ..sort((a, b) => (b.purchasedAt ?? DateTime(2100)).compareTo(a.purchasedAt ?? DateTime(2100)));

        // Grouped view: one heading per category, in the catalog's order.
        List<Widget> pendingRows() {
          if (!grouped) return [for (final p in pending) _ProductRow(list: list, product: p, user: user, canEdit: canEdit)];
          final rows = <Widget>[];
          for (final c in Catalog.categories) {
            final inCat = pending.where((p) => Catalog.category(p.categoryId).id == c.id).toList();
            if (inCat.isEmpty) continue;
            rows.add(Padding(
              padding: const EdgeInsets.only(top: 6, bottom: 4),
              child: Text(c.label(bn), style: Theme.of(context).textTheme.labelMedium?.copyWith(fontWeight: FontWeight.w700)),
            ));
            rows.addAll(inCat.map((p) => _ProductRow(list: list, product: p, user: user, canEdit: canEdit)));
          }
          return rows;
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            if (suggestionRow != null) suggestionRow,
            if (usedCategories.length > 1)
              SizedBox(
                height: 44,
                child: ListView(scrollDirection: Axis.horizontal, children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(bn ? 'সব' : 'All'),
                      selected: filter == null,
                      onSelected: (_) => ref.read(_categoryFilterProvider(list.id).notifier).state = null,
                    ),
                  ),
                  for (final c in usedCategories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(Catalog.category(c).label(bn)),
                        selected: filter == c,
                        onSelected: (_) => ref.read(_categoryFilterProvider(list.id).notifier).state = c,
                      ),
                    ),
                ]),
              ),
            if (pending.isNotEmpty) _SectionTitle(s.remaining),
            ...pendingRows(),
            if (done.isNotEmpty) _SectionTitle(s.bought),
            for (final p in done) _ProductRow(list: list, product: p, user: user, canEdit: canEdit),
          ],
        );
      },
    );
  }
}

/// "Often bought" chips; a clock marks items probably running out.
class _Suggestions extends ConsumerWidget {
  const _Suggestions({required this.list, required this.user, required this.items});

  final ShoppingList list;
  final AppUser user;
  final List<ItemSuggestion> items;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.auto_awesome, size: 16, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Text(s.oftenBought, style: theme.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700)),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 8, runSpacing: 4, children: [
          for (final item in items)
            ActionChip(
              avatar: Icon(item.dueSoon ? Icons.schedule : Icons.add, size: 18),
              label: Text(item.name),
              tooltip: item.dueSoon ? s.probablyRunningOut(item.name) : s.addItemNamed(item.name),
              onPressed: () {
                fireAndReport(
                  context,
                  ref.read(listRepositoryProvider).addProduct(list, rememberedDraft(ref, ProductDraft(name: item.name, categoryId: item.categoryId, unit: QuickParser.unitFor(item.name))), user),
                  s.somethingWrong,
                );
              },
            ),
        ]),
      ]),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 6),
        child: Text(text,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      );
}

class _ProductRow extends ConsumerWidget {
  const _ProductRow({required this.list, required this.product, required this.user, required this.canEdit});

  final ShoppingList list;
  final Product product;
  final AppUser user;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bnText = ref.watch(settingsProvider).languageCode == 'bn';
    final bn = ref.watch(bnDigitsProvider);
    final repo = ref.read(listRepositoryProvider);
    final scheme = Theme.of(context).colorScheme;
    final p = product;
    final isBuyer = p.purchasedBy == user.uid;
    // The owner can clear a bought item, e.g. one left by a member who has
    // gone; the buyer's own expense record stays with them.
    final isOwner = list.roleOf(user.uid) == ListRole.owner;
    final canToggle = canEdit && (!p.isPurchased || isBuyer);

    final brand = p.brand?.trim() ?? '';
    final qty = '${formatQuantity(p.quantity, bengaliDigits: bn)} ${Catalog.unitLabel(p.unit, bnText)}${brand.isEmpty ? '' : ' · $brand'}';
    final missing = p.notFound && !p.isPurchased;
    final meta = p.isPurchased
        ? '$qty · ${s.boughtBy(firstName(p.purchasedByName ?? ''))}'
        : missing
            ? '$qty · ${s.notFoundBy(firstName(p.notFoundByName ?? ''))}'
            : '$qty · ${Catalog.category(p.categoryId).label(bnText)}${list.isShared ? ' · ${s.addedBy(firstName(p.addedByName))}' : ''}';
    // At the market: a quick "not found" mark on items still to buy.
    final atMarket = canEdit && !p.isPurchased && list.activeShoppers(DateTime.now()).contains(user.uid);
    // Who bought it, as a face: the buyer's photo, or their initial.
    final buyerName = p.purchasedByName ?? list.memberNames[p.purchasedBy] ?? '?';
    final price = p.isPurchased ? p.effectivePrice : p.estimatedPrice;

    Future<void> toggle() async {
      if (!canToggle) {
        if (p.isPurchased) showMessage(context, s.onlyBuyerCanUndo);
        return;
      }
      final buying = !p.isPurchased;
      final messenger = ScaffoldMessenger.maybeOf(context);
      repo.setPurchased(list, p, buying, user).catchError((Object e) {
        // The rules reject buying an item someone else already bought (it
        // would be counted twice). Say so plainly.
        final text = buying && e is FirebaseException && e.code == 'permission-denied'
            ? s.alreadyBoughtByOther
            : withErrorCode(s.somethingWrong, e);
        messenger?.showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating));
      });
    }

    Future<void> edit() async {
      if (!canEdit) return;
      final result = await showProductEditor(
        context,
        product: p,
        priceLocked: p.isPurchased && !isBuyer,
        canRemove: !p.isPurchased || isBuyer || isOwner,
      );
      if (result == null || !context.mounted) return;
      if (result.remove) {
        fireAndReport(context, repo.removeProduct(list, p, user), s.somethingWrong);
        showMessage(context, s.removed);
      } else if (result.draft != null) {
        final d = result.draft!;
        fireAndReport(context, repo.updateProduct(list, p, d, user, actualPrice: result.actualPrice), s.somethingWrong);
        // A renamed scanned item also corrects what the barcode means.
        final code = p.barcode;
        if (code != null && (d.name.trim() != p.name || d.categoryId != p.categoryId || d.unit != p.unit)) {
          ref.read(catalogRepositoryProvider).correct(code, name: d.name, categoryId: d.categoryId, unit: d.unit, uid: user.uid);
        }
      }
    }

    // Swipe left to remove, with Undo: the item disappears at once and is
    // deleted when the message goes away.
    final canRemove = canEdit && (!p.isPurchased || isBuyer || isOwner);
    void swipeRemove() {
      final removing = ref.read(removingItemsProvider(list.id).notifier);
      removing.state = {...removing.state, p.id};
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger
          .showSnackBar(SnackBar(
            content: Text('${p.name} · ${s.removed}'),
            behavior: SnackBarBehavior.floating,
            action: SnackBarAction(label: s.undo, onPressed: () {}),
          ))
          .closed
          .then((reason) {
        if (reason == SnackBarClosedReason.action) {
          removing.state = {...removing.state}..remove(p.id);
          return;
        }
        repo.removeProduct(list, p, user).catchError((Object e) {
          messenger.showSnackBar(SnackBar(content: Text(withErrorCode(s.somethingWrong, e)), behavior: SnackBarBehavior.floating));
        });
        // Let the deletion reach the list before forgetting it here.
        Future<void>.delayed(const Duration(seconds: 2), () => removing.state = {...removing.state}..remove(p.id));
      });
    }

    final row = Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: p.isPurchased ? scheme.surfaceContainerHighest.withValues(alpha: 0.5) : scheme.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: p.isPurchased ? BorderSide.none : BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: edit,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(4, 6, 12, 6),
            child: Row(children: [
              IconButton(
                onPressed: toggle,
                tooltip: p.isPurchased ? s.unmarkBought(p.name) : s.markBought(p.name),
                icon: Icon(
                  p.isPurchased ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  color: p.isPurchased ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
              ItemIcon(name: p.name, categoryId: p.categoryId, iconKey: p.iconKey, size: 36, faded: p.isPurchased),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(
                    p.name,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: p.isPurchased ? FontWeight.w400 : FontWeight.w600,
                      decoration: p.isPurchased ? TextDecoration.lineThrough : null,
                      color: p.isPurchased ? scheme.onSurfaceVariant : scheme.onSurface,
                    ),
                  ),
                  Row(children: [
                    if (p.isPurchased) ...[
                      InitialAvatar(name: buyerName, photoUrl: list.photoOf(p.purchasedBy), size: 18),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(meta, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: missing ? scheme.error : scheme.onSurfaceVariant)),
                    ),
                  ]),
                ]),
              ),
              if (p.hasPendingWrites)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Icon(Icons.cloud_upload_outlined, size: 16, color: scheme.onSurfaceVariant, semanticLabel: s.offlineSaved),
                ),
              if (price != null && price > 0)
                Text(formatTaka(price, bengaliDigits: bn), style: const TextStyle(fontWeight: FontWeight.w600)),
              if (atMarket)
                IconButton(
                  tooltip: p.notFound ? s.markFound(p.name) : s.markNotFound(p.name),
                  isSelected: p.notFound,
                  color: p.notFound ? scheme.error : scheme.onSurfaceVariant,
                  onPressed: () => fireAndReport(context, repo.setNotFound(list, p, user, !p.notFound), s.somethingWrong),
                  icon: const Icon(Icons.remove_shopping_cart_outlined),
                  selectedIcon: const Icon(Icons.remove_shopping_cart),
                ),
            ]),
          ),
        ),
      ),
    );
    if (!canRemove) return row;
    return Dismissible(
      key: ValueKey('swipe-${p.id}'),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => swipeRemove(),
      background: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(color: scheme.errorContainer, borderRadius: BorderRadius.circular(14)),
        child: Icon(Icons.delete_outline, color: scheme.onErrorContainer, semanticLabel: s.removeProduct),
      ),
      child: row,
    );
  }
}

/// "I am at the market": who is shopping right now, and the button to say
/// so. The others see it and can add last-minute items.
class _MarketBanner extends ConsumerWidget {
  const _MarketBanner({required this.list, required this.user, required this.canEdit});
  final ShoppingList list;
  final AppUser user;
  final bool canEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final scheme = Theme.of(context).colorScheme;
    final shoppers = list.activeShoppers(DateTime.now());
    final meShopping = shoppers.contains(user.uid);
    final others = [for (final id in shoppers) if (id != user.uid) firstName(list.memberNames[id] ?? '?')].join(', ');
    if (shoppers.isEmpty && !canEdit) return const SizedBox.shrink();
    final text = meShopping
        ? (others.isEmpty ? s.youAtMarket : s.youAndOthersAtMarket(others))
        : (others.isNotEmpty ? s.atMarket(others) : s.goingShoppingHelp);
    final active = shoppers.isNotEmpty;
    final fg = active ? scheme.onPrimaryContainer : scheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
        decoration: BoxDecoration(
          color: active ? scheme.primaryContainer : scheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(children: [
          Icon(active ? Icons.shopping_cart : Icons.shopping_cart_outlined, size: 20, color: fg),
          const SizedBox(width: 8),
          Expanded(child: Text(text, style: Theme.of(context).textTheme.bodySmall?.copyWith(color: fg))),
          if (canEdit)
            TextButton(
              onPressed: () => fireAndReport(
                context,
                ref.read(listRepositoryProvider).setShopping(list, user, !meShopping),
                s.somethingWrong,
              ),
              child: Text(meShopping ? s.doneShopping : s.goingShopping),
            ),
        ]),
      ),
    );
  }
}

/// Bottom input: type "২ কেজি চাল" and press enter.
class _AddBar extends ConsumerStatefulWidget {
  const _AddBar({required this.list, required this.user});
  final ShoppingList list;
  final AppUser user;

  @override
  ConsumerState<_AddBar> createState() => _AddBarState();
}

class _AddBarState extends ConsumerState<_AddBar> {
  final _controller = TextEditingController();
  final _focus = FocusNode();

  @override
  void dispose() {
    _controller.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = _controller.text.trim();
    if (text.isEmpty) return;
    final s = ref.read(stringsProvider);
    final bn = ref.read(bnDigitsProvider);
    final history = ref.read(purchaseHistoryProvider).valueOrNull ?? const <PurchaseRecord>[];
    // "চিনি, ২ কেজি চাল আর ডিম" becomes three items, as with voice input; what
    // was not typed comes from last time (amount, unit, price).
    final drafts = rememberedDrafts(ref, text).map((d) => SuggestionEngine.withLearnedCategory(d, history)).toList();
    if (drafts.isEmpty) return;
    final existing = ref.read(productsProvider(widget.list.id)).valueOrNull ?? const <Product>[];
    final duplicates = drafts
        .where((d) => existing.any((p) => !p.isPurchased && SuggestionEngine.sameItem(p.name, d.name)))
        .map((d) => d.name)
        .toList();
    if (duplicates.isNotEmpty) {
      final ok = await confirm(context,
          title: duplicates.join(', '), body: s.possibleDuplicate, confirmLabel: s.addAnyway, cancelLabel: s.cancel);
      if (!ok || !mounted) return;
    }
    final repo = ref.read(listRepositoryProvider);
    for (final draft in drafts) {
      fireAndReport(context, repo.addProduct(widget.list, draft, widget.user), s.somethingWrong);
    }
    if (drafts.length > 1) showMessage(context, s.addedCount(formatNumber(drafts.length, bengaliDigits: bn), widget.list.name));
    _controller.clear();
    _focus.requestFocus();
  }

  /// A list written elsewhere (WhatsApp, notes), pasted in one go.
  Future<void> _pasteList() async {
    final s = ref.read(stringsProvider);
    final bn = ref.read(bnDigitsProvider);
    final items = await showPasteList(context);
    if (items == null || items.isEmpty || !mounted) return;
    final history = ref.read(purchaseHistoryProvider).valueOrNull ?? const <PurchaseRecord>[];
    final drafts = [for (final d in items) SuggestionEngine.withLearnedCategory(d, history)];
    fireAndReport(context, ref.read(listRepositoryProvider).addProducts(widget.list, drafts, widget.user), s.somethingWrong);
    showMessage(context, s.addedCount(formatNumber(drafts.length, bengaliDigits: bn), widget.list.name));
  }

  Future<void> _voice() async {
    final s = ref.read(stringsProvider);
    final bn = ref.read(bnDigitsProvider);
    final items = await showVoiceInput(context);
    if (items == null || items.isEmpty || !mounted) return;
    final repo = ref.read(listRepositoryProvider);
    final history = ref.read(purchaseHistoryProvider).valueOrNull ?? const <PurchaseRecord>[];
    for (final draft in items) {
      fireAndReport(context, repo.addProduct(widget.list, SuggestionEngine.withLearnedCategory(rememberedDraft(ref, draft), history), widget.user), s.somethingWrong);
    }
    showMessage(context, s.addedCount(formatNumber(items.length, bengaliDigits: bn), widget.list.name));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    final scheme = Theme.of(context).colorScheme;
    final waiting = waitingNames(ref.watch(productsProvider(widget.list.id)).valueOrNull ?? const <Product>[]);
    return Material(
      color: scheme.surface,
      child: SafeArea(
        top: false,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: NameSuggestions(
              controller: _controller,
              onList: waiting,
              onPicked: (text) {
                _controller.text = text;
                _submit();
              },
            ),
          ),
          Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _controller,
                focusNode: _focus,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  hintText: s.addProductHint,
                  fillColor: Theme.of(context).scaffoldBackgroundColor,
                  suffixIcon: IconButton(
                    tooltip: s.pasteList,
                    onPressed: _pasteList,
                    icon: const Icon(Icons.content_paste_go),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            IconButton.outlined(
              style: IconButton.styleFrom(minimumSize: const Size(48, 52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              tooltip: s.scanBarcode,
              onPressed: () => scanAndAdd(context, ref, widget.list, widget.user),
              icon: const Icon(Icons.qr_code_scanner),
            ),
            const SizedBox(width: 6),
            IconButton.outlined(
              style: IconButton.styleFrom(minimumSize: const Size(48, 52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14))),
              tooltip: s.voiceInput,
              onPressed: _voice,
              icon: const Icon(Icons.mic_none),
            ),
            const SizedBox(width: 6),
            IconButton.filled(
              style: IconButton.styleFrom(
                backgroundColor: scheme.onPrimaryContainer,
                foregroundColor: Colors.white,
                minimumSize: const Size(52, 52),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              tooltip: s.addProductHint,
              onPressed: _submit,
              icon: const Icon(Icons.add),
            ),
          ]),
          ),
        ]),
      ),
    );
  }
}
