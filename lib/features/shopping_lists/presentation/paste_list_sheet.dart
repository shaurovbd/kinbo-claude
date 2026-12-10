import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/catalog.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/feedback.dart';
import '../../quick_input/data/list_photo_reader.dart';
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

  /// True while a photo is being read.
  bool _reading = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  /// A photo of a written list, read by Gemini into the text box, where the
  /// person can check and fix it before adding.
  Future<void> _photo(ImageSource source) async {
    final s = ref.read(stringsProvider);
    final XFile? picked;
    try {
      picked = await ImagePicker().pickImage(source: source, maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
    } catch (e) {
      if (mounted) showMessage(context, withErrorCode(s.photoReadFailed, e));
      return;
    }
    if (picked == null || !mounted) return;
    setState(() => _reading = true);
    try {
      final text = await ref.read(listPhotoReaderProvider).read(await picked.readAsBytes());
      if (!mounted) return;
      if (text.isEmpty) {
        showMessage(context, s.photoNoList);
        return;
      }
      setState(() {
        final before = _text.text.trim();
        _text.text = before.isEmpty ? text : '$before\n$text';
        _skipped.clear();
      });
    } catch (e) {
      if (mounted) showMessage(context, withErrorCode(s.photoReadFailed, e));
    } finally {
      if (mounted) setState(() => _reading = false);
    }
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
          Wrap(spacing: 8, runSpacing: 4, children: [
            OutlinedButton.icon(
              onPressed: _reading ? null : _paste,
              icon: const Icon(Icons.content_paste),
              label: Text(s.pasteFromClipboard),
            ),
            OutlinedButton.icon(
              onPressed: _reading ? null : () => _photo(ImageSource.camera),
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(s.photoOfList),
            ),
            OutlinedButton.icon(
              onPressed: _reading ? null : () => _photo(ImageSource.gallery),
              icon: const Icon(Icons.photo_library_outlined),
              label: Text(s.photoFromGallery),
            ),
          ]),
          if (_reading) ...[
            const SizedBox(height: 12),
            Row(children: [
              const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 12),
              Expanded(child: Text(s.photoReading)),
            ]),
          ],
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
