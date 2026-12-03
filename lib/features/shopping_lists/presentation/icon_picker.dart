import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/widgets/feedback.dart';
import '../../authentication/presentation/auth_providers.dart';
import '../domain/item_icons.dart';
import 'item_icon.dart';
import 'list_providers.dart';

/// All item pictures in a grid. Returns the chosen key, ItemIcons.none for
/// "no picture", or null when closed. At the bottom, the person can ask for
/// a new picture for [name].
Future<String?> showIconPicker(BuildContext context, WidgetRef ref, {required String name}) {
  final s = ref.read(stringsProvider);
  final keys = ItemIcons.names.keys.toList()
    ..sort((a, b) => ItemIcons.label(a, bangla: s.bn).compareTo(ItemIcons.label(b, bangla: s.bn)));
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      maxChildSize: 0.95,
      builder: (ctx, scroll) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text('${s.pickPicture}: $name',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
        ),
        Expanded(
          child: GridView.builder(
            controller: scroll,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(maxCrossAxisExtent: 92, mainAxisExtent: 96),
            itemCount: keys.length + 1,
            itemBuilder: (ctx, i) {
              final key = i == 0 ? ItemIcons.none : keys[i - 1];
              final label = i == 0 ? s.noPicture : ItemIcons.label(key, bangla: s.bn);
              return InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => Navigator.pop(ctx, key),
                child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                  i == 0
                      ? const SizedBox(width: 48, height: 48, child: Icon(Icons.hide_image_outlined, size: 32))
                      : ItemIcon(name: '', iconKey: key, size: 48),
                  const SizedBox(height: 4),
                  Text(label, maxLines: 2, textAlign: TextAlign.center, overflow: TextOverflow.ellipsis, style: Theme.of(ctx).textTheme.labelSmall),
                ]),
              );
            },
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(48)),
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(s.requestPicture, textAlign: TextAlign.center),
              onPressed: () {
                final user = ref.read(currentUserProvider);
                if (user != null && name.trim().isNotEmpty) {
                  ref.read(listRepositoryProvider).requestIcon(name, user).catchError((Object _) {});
                }
                Navigator.pop(ctx);
                showMessage(context, s.pictureRequested);
              },
            ),
          ),
        ),
      ]),
    ),
  );
}
