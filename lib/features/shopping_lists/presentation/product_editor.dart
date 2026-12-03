import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/catalog.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/utils/formatters.dart';
import '../domain/models.dart';
import 'icon_picker.dart';
import 'item_icon.dart';

/// Result of the editor sheet.
class ProductEdit {
  const ProductEdit({this.draft, this.actualPrice, this.remove = false});
  final ProductDraft? draft;
  final num? actualPrice;
  final bool remove;
}

/// Bottom sheet to edit an item's name, quantity, unit, prices, category and
/// note. [priceLocked] hides price/category changes for bought items that
/// someone else paid for.
Future<ProductEdit?> showProductEditor(
  BuildContext context, {
  required Product product,
  required bool priceLocked,
  required bool canRemove,
}) {
  return showModalBottomSheet<ProductEdit>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ProductEditor(product: product, priceLocked: priceLocked, canRemove: canRemove),
  );
}

class _ProductEditor extends ConsumerStatefulWidget {
  const _ProductEditor({required this.product, required this.priceLocked, required this.canRemove});

  final Product product;
  final bool priceLocked;
  final bool canRemove;

  @override
  ConsumerState<_ProductEditor> createState() => _ProductEditorState();
}

class _ProductEditorState extends ConsumerState<_ProductEditor> {
  late final TextEditingController _name;
  late final TextEditingController _qty;
  late final TextEditingController _est;
  late final TextEditingController _actual;
  late final TextEditingController _note;
  late String _unit;
  late String _category;
  String? _iconKey;

  @override
  void initState() {
    super.initState();
    final p = widget.product;
    String n(num? v) => v == null ? '' : formatQuantity(v, bengaliDigits: false);
    _name = TextEditingController(text: p.name);
    _qty = TextEditingController(text: n(p.quantity));
    _est = TextEditingController(text: n(p.estimatedPrice));
    _actual = TextEditingController(text: n(p.actualPrice));
    _note = TextEditingController(text: p.note ?? '');
    _unit = Catalog.units.containsKey(p.unit) ? p.unit : 'pcs';
    _category = p.categoryId;
    _iconKey = p.iconKey;
  }

  Future<void> _pickIcon() async {
    final picked = await showIconPicker(context, ref, name: _name.text.trim().isEmpty ? widget.product.name : _name.text.trim());
    if (picked != null && mounted) setState(() => _iconKey = picked);
  }

  @override
  void dispose() {
    for (final c in [_name, _qty, _est, _actual, _note]) {
      c.dispose();
    }
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    Navigator.pop(
      context,
      ProductEdit(
        draft: ProductDraft(
          name: name,
          quantity: parseNumber(_qty.text) ?? 1,
          unit: _unit,
          categoryId: _category,
          estimatedPrice: parseNumber(_est.text),
          note: _note.text.trim().isEmpty ? null : _note.text.trim(),
          iconKey: _iconKey,
        ),
        actualPrice: parseNumber(_actual.text),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    final bn = ref.watch(settingsProvider).languageCode == 'bn';
    final bought = widget.product.isPurchased;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Row(children: [
            Expanded(child: Text(s.editProduct, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
            if (widget.canRemove)
              IconButton(
                tooltip: s.removeProduct,
                color: Theme.of(context).colorScheme.error,
                onPressed: () => Navigator.pop(context, const ProductEdit(remove: true)),
                icon: const Icon(Icons.delete_outline),
              ),
            // The picture: tap to choose another, or none.
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: _pickIcon,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _name,
                    builder: (_, v, __) => ItemIcon(name: v.text, categoryId: _category, iconKey: _iconKey, size: 48),
                  ),
                  Text(s.changePicture, style: Theme.of(context).textTheme.labelSmall?.copyWith(color: Theme.of(context).colorScheme.primary)),
                ]),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextField(controller: _name, decoration: InputDecoration(labelText: s.productName)),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: TextField(
                controller: _qty,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: s.quantity),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _unit,
                decoration: InputDecoration(labelText: s.unit),
                items: [
                  for (final u in Catalog.units.keys) DropdownMenuItem(value: u, child: Text(Catalog.unitLabel(u, bn))),
                ],
                onChanged: (v) => setState(() => _unit = v ?? _unit),
              ),
            ),
          ]),
          const SizedBox(height: 12),
          TextField(
            controller: _est,
            enabled: !widget.priceLocked,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: s.estimatedPrice),
          ),
          if (bought) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _actual,
              enabled: !widget.priceLocked,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(labelText: s.actualPrice),
            ),
          ],
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: Catalog.categories.any((c) => c.id == _category) ? _category : 'other',
            decoration: InputDecoration(labelText: s.category),
            items: [
              for (final c in Catalog.categories) DropdownMenuItem(value: c.id, child: Text(c.label(bn))),
            ],
            onChanged: widget.priceLocked ? null : (v) => setState(() => _category = v ?? _category),
          ),
          const SizedBox(height: 12),
          TextField(controller: _note, decoration: InputDecoration(labelText: s.note), maxLines: 2),
          if (widget.priceLocked)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(s.onlyBuyerCanUndo, style: Theme.of(context).textTheme.bodySmall),
            ),
          const SizedBox(height: 20),
          FilledButton(onPressed: _save, child: Text(s.save)),
          if (widget.canRemove) ...[
            const SizedBox(height: 8),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error, minimumSize: const Size.fromHeight(48)),
              onPressed: () => Navigator.pop(context, const ProductEdit(remove: true)),
              icon: const Icon(Icons.delete_outline),
              label: Text(s.removeProduct),
            ),
          ],
        ]),
      ),
    );
  }
}
