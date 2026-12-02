import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/catalog.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/utils/formatters.dart';
import '../domain/list_templates.dart';
import '../domain/models.dart';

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

/// Step 1: an empty list or one of the ready-made lists.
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
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
            child: Text(s.readyMadeLists, style: text.titleSmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant)),
          ),
          for (final t in ListTemplates.all)
            ListTile(
              leading: CircleAvatar(child: Icon(_icons[t.id] ?? Icons.checklist)),
              title: Text(t.name(bangla: s.bn)),
              subtitle: Text(s.itemCount(formatNumber(t.items.length, bengaliDigits: bn))),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                final choice = await showTemplatePreview(context, t);
                if (choice != null && context.mounted) Navigator.pop(context, choice);
              },
            ),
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

/// Step 2: name the list and untick what is not needed.
Future<TemplateChoice?> showTemplatePreview(BuildContext context, ListTemplate template) {
  return showModalBottomSheet<TemplateChoice>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _TemplatePreview(template: template),
  );
}

class _TemplatePreview extends ConsumerStatefulWidget {
  const _TemplatePreview({required this.template});

  final ListTemplate template;

  @override
  ConsumerState<_TemplatePreview> createState() => _TemplatePreviewState();
}

class _TemplatePreviewState extends ConsumerState<_TemplatePreview> {
  late final TextEditingController _name =
      TextEditingController(text: widget.template.name(bangla: ref.read(stringsProvider).bn));
  late final List<bool> _picked = List.filled(widget.template.items.length, true);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final count = _picked.where((p) => p).length;
    final name = _name.text.trim();
    final canCreate = count > 0 && name.isNotEmpty && name.length <= 80;

    void create() {
      final items = [
        for (final (i, item) in widget.template.items.indexed)
          if (_picked[i]) item.draft(bangla: s.bn),
      ];
      Navigator.pop(context, TemplateChoice(name, items));
    }

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: TextField(
              controller: _name,
              maxLength: 80,
              decoration: InputDecoration(labelText: s.listName, counterText: ''),
              onChanged: (_) => setState(() {}),
            ),
          ),
          Flexible(
            child: ListView(shrinkWrap: true, children: [
              for (final (i, item) in widget.template.items.indexed)
                CheckboxListTile(
                  value: _picked[i],
                  onChanged: (v) => setState(() => _picked[i] = v ?? false),
                  title: Text(s.bn ? item.bn : item.en),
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
                child: Text(s.createWithItems(formatNumber(count, bengaliDigits: bn))),
              ),
            ),
          ),
        ]),
      ),
    );
  }
}
