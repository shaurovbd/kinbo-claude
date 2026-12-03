import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/catalog.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/utils/formatters.dart';
import '../domain/models.dart';
import '../domain/quick_parser.dart';
import 'item_icon.dart';
import 'list_providers.dart';

/// Paste a list written elsewhere (WhatsApp, Messenger, notes). Shows the
/// items found; each can be left out. Returns the chosen ones.
Future<List<ProductDraft>?> showPasteList(BuildContext context) => showModalBottomSheet<List<ProductDraft>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _PasteListSheet(),
    );

class _PasteListSheet extends ConsumerStatefulWidget {
  const _PasteListSheet();

  @override
  ConsumerState<_PasteListSheet> createState() => _PasteListSheetState();
}

class _PasteListSheetState extends ConsumerState<_PasteListSheet> {
  final _text = TextEditingController();

  /// Items the person unticked, by position.
  final _skipped = <int>{};

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  // Read only on a tap: Android shows a notice whenever an app reads the clipboard.
  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty || !mounted) return;
    setState(() {
      _text.text = text;
      _skipped.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final theme = Theme.of(context);
    final drafts = rememberedDrafts(ref, QuickParser.cleanPasted(_text.text));
    final chosen = [for (final (i, d) in drafts.indexed) if (!_skipped.contains(i)) d];

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(s.pasteList, style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 4),
          Text(s.pasteListHelp, style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 12),
          TextField(
            controller: _text,
            minLines: 4,
            maxLines: 8,
            keyboardType: TextInputType.multiline,
            onChanged: (_) => setState(_skipped.clear),
            decoration: InputDecoration(hintText: s.pasteListHint),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              onPressed: _paste,
              icon: const Icon(Icons.content_paste),
              label: Text(s.pasteFromClipboard),
            ),
          ),
          if (drafts.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(s.itemsFound(formatNumber(drafts.length, bengaliDigits: bn)), style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final (i, d) in drafts.indexed)
              CheckboxListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: !_skipped.contains(i),
                onChanged: (on) => setState(() {
                  if (on == true) {
                    _skipped.remove(i);
                  } else {
                    _skipped.add(i);
                  }
                }),
                secondary: ItemIcon(name: d.name, categoryId: d.categoryId, iconKey: d.iconKey, size: 30),
                title: Text(d.name),
                subtitle: Text('${formatQuantity(d.quantity, bengaliDigits: bn)} ${Catalog.unitLabel(d.unit, s.bn)}'),
              ),
          ],
          const SizedBox(height: 16),
          FilledButton(
            onPressed: chosen.isEmpty ? null : () => Navigator.pop(context, chosen),
            child: Text(s.addItemsCount(formatNumber(chosen.length, bengaliDigits: bn))),
          ),
        ]),
      ),
    );
  }
}
