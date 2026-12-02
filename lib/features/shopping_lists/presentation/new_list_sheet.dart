import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/catalog.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/utils/formatters.dart';
import '../domain/list_templates.dart';
import '../domain/models.dart';
import '../domain/recipes.dart';
import 'item_icon.dart';

/// What the person chose in the "new list" sheet.
sealed class NewListChoice {
  const NewListChoice();
}

class EmptyListChoice extends NewListChoice {
  const EmptyListChoice();
}

class TemplateChoice extends NewListChoice {
  const TemplateChoice(this.name, this.items);
  final String name;
  final List<ProductDraft> items;
}

/// Step 1: an empty list, a ready-made list, or a dish's ingredients.
Future<NewListChoice?> showNewListSheet(BuildContext context) {
  return showModalBottomSheet<NewListChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _ChooseSheet(),
  );
}

class _ChooseSheet extends ConsumerWidget {
  const _ChooseSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final text = Theme.of(context).textTheme;
    Widget heading(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
          child: Text(title, style: text.titleSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
        );
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 12), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(s.newList, style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          ),
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.add)),
            title: Text(s.emptyList),
            onTap: () => Navigator.pop(context, const EmptyListChoice()),
          ),
          heading(s.readyMadeLists),
          for (final t in ListTemplates.all)
            ListTile(
              leading: CircleAvatar(child: Icon(_icons[t.id] ?? Icons.checklist)),
              title: Text(t.name(bangla: s.bn)),
              subtitle: Text(s.itemCount(formatNumber(t.items.length, bengaliDigits: bn))),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final choice = await showItemsPreview(
                  context,
                  initialName: t.name(bangla: s.bn),
                  itemsFor: (_) => [for (final i in t.items) i.draft(bangla: s.bn)],
                );
                if (choice != null && context.mounted) Navigator.pop(context, choice);
              },
            ),
          heading(s.fromRecipe),
          for (final r in Recipes.all) _RecipeTile(recipe: r, askName: true),
        ]),
      ),
    );
  }

  static const _icons = {
    'monthly': Icons.calendar_month_outlined,
    'weekly': Icons.shopping_basket_outlined,
    'ramadan': Icons.nightlight_outlined,
    'guests': Icons.restaurant_outlined,
    'household': Icons.cleaning_services_outlined,
  };
}

class _RecipeTile extends ConsumerWidget {
  const _RecipeTile({required this.recipe, required this.askName});

  final Recipe recipe;
  final bool askName;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    return ListTile(
      leading: const CircleAvatar(child: Icon(Icons.soup_kitchen_outlined)),
      title: Text(recipe.name(bangla: s.bn)),
      subtitle: Text(s.itemCount(formatNumber(recipe.items.length, bengaliDigits: bn))),
      trailing: const Icon(Icons.chevron_right),
      onTap: () async {
        final choice = await showItemsPreview(
          context,
          initialName: recipe.name(bangla: s.bn),
          askName: askName,
          people: recipe.serves,
          itemsFor: (people) => recipe.drafts(bangla: s.bn, people: people),
        );
        if (choice != null && context.mounted) Navigator.pop(context, choice);
      },
    );
  }
}

/// Picks a dish, then its ingredients, for an existing list. Returns the
/// items to add, or null.
Future<List<ProductDraft>?> showRecipeIngredients(BuildContext context) async {
  final choice = await showModalBottomSheet<NewListChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _RecipeSheet(),
  );
  return choice is TemplateChoice ? choice.items : null;
}

class _RecipeSheet extends ConsumerWidget {
  const _RecipeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: ListView(shrinkWrap: true, padding: const EdgeInsets.only(bottom: 12), children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(s.addIngredients, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          ),
          for (final r in Recipes.all) _RecipeTile(recipe: r, askName: false),
        ]),
      ),
    );
  }
}

/// Step 2: name the list (when [askName]), choose how many people (when
/// [people] is set) and untick what is not needed.
Future<TemplateChoice?> showItemsPreview(
  BuildContext context, {
  required String initialName,
  required List<ProductDraft> Function(int people) itemsFor,
  int? people,
  bool askName = true,
}) {
  return showModalBottomSheet<TemplateChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _ItemsPreview(initialName: initialName, itemsFor: itemsFor, people: people, askName: askName),
  );
}

class _ItemsPreview extends ConsumerStatefulWidget {
  const _ItemsPreview({required this.initialName, required this.itemsFor, required this.people, required this.askName});

  final String initialName;
  final List<ProductDraft> Function(int people) itemsFor;
  final int? people;
  final bool askName;

  @override
  ConsumerState<_ItemsPreview> createState() => _ItemsPreviewState();
}

class _ItemsPreviewState extends ConsumerState<_ItemsPreview> {
  late final TextEditingController _name = TextEditingController(text: widget.initialName);
  late int _people = widget.people ?? 4;
  late final List<bool> _picked = List.filled(widget.itemsFor(_people).length, true);

  static const _minPeople = 1, _maxPeople = 30;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final items = widget.itemsFor(_people);
    final count = _picked.where((p) => p).length;
    final name = _name.text.trim();
    final canCreate = count > 0 && (!widget.askName || (name.isNotEmpty && name.length <= 80));
    String n(num v) => formatNumber(v, bengaliDigits: bn);

    void create() {
      Navigator.pop(context, TemplateChoice(name, [
        for (final (i, item) in items.indexed)
          if (_picked[i]) item,
      ]));
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: widget.askName
                ? TextField(
                    controller: _name,
                    maxLength: 80,
                    decoration: InputDecoration(labelText: s.listName, counterText: ''),
                    onChanged: (_) => setState(() {}),
                  )
                : Align(
                    alignment: Alignment.centerLeft,
                    child: Text(widget.initialName, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  ),
          ),
          if (widget.people != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 4),
              child: Row(children: [
                Expanded(child: Text(s.servings)),
                IconButton(
                  tooltip: s.fewerPeople,
                  onPressed: _people > _minPeople ? () => setState(() => _people--) : null,
                  icon: const Icon(Icons.remove_circle_outline),
                ),
                Text(s.people(n(_people)), style: const TextStyle(fontWeight: FontWeight.w700)),
                IconButton(
                  tooltip: s.morePeople,
                  onPressed: _people < _maxPeople ? () => setState(() => _people++) : null,
                  icon: const Icon(Icons.add_circle_outline),
                ),
              ]),
            ),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final (i, item) in items.indexed)
                CheckboxListTile(
                  value: _picked[i],
                  onChanged: (v) => setState(() => _picked[i] = v ?? false),
                  secondary: ItemIcon(name: item.name, categoryId: item.categoryId, size: 36),
                  title: Text(item.name),
                  subtitle: Text(
                    '${formatQuantity(item.quantity, bengaliDigits: bn)} ${Catalog.unitLabel(item.unit, s.bn)}'
                    ' · ${Catalog.category(item.categoryId).label(s.bn)}',
                  ),
                ),
            ]),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: FilledButton(
                onPressed: canCreate ? create : null,
                child: Text(widget.askName ? s.createWithItems(n(count)) : s.addItems(n(count))),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
