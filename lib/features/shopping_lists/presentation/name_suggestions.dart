import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/catalog.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/utils/formatters.dart';
import '../domain/item_memory.dart';
import '../domain/models.dart';
import '../domain/quick_parser.dart';
import '../domain/recipes.dart';
import 'item_icon.dart';
import 'list_providers.dart';

/// Names that match what is being typed, as chips. Picking one completes the
/// text: "২ কেজি পেঁ" + পেঁয়াজ = "২ কেজি পেঁয়াজ".
class NameSuggestions extends ConsumerWidget {
  const NameSuggestions({super.key, required this.controller, required this.onPicked, this.onList = const []});

  final TextEditingController controller;

  /// Gets the completed text.
  final ValueChanged<String> onPicked;

  /// Names already waiting on the list; not suggested again.
  final Iterable<String> onList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.s;
    final bn = ref.watch(bnDigitsProvider);
    final memory = ref.watch(itemMemoryProvider).valueOrNull ?? const <String, RememberedItem>{};
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        final text = value.text;
        // Only while typing one item; several items are split on commas.
        if (text.trim().isEmpty || RegExp(r'[,،।;]|\s(আর|এবং|and)\s').hasMatch(text)) return const SizedBox.shrink();
        final typedName = QuickParser.parseDetailed(text).draft.name;
        final names = ItemMemory.complete(typedName, memory, Recipes.itemNames(bangla: s.bn), onList: onList);
        if (names.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 44,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            children: [
              for (final name in names)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ActionChip(
                    avatar: ItemIcon(name: name, iconKey: memory[ItemMemory.key(name)]?.iconKey, size: 22),
                    label: Text(_label(name, memory, bn, s.bn)),
                    onPressed: () {
                      final t = text.trimRight();
                      final done = t.endsWith(typedName) ? '${t.substring(0, t.length - typedName.length)}$name' : name;
                      onPicked(done);
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// "পেঁয়াজ · ২ কেজি" when the amount is remembered.
  static String _label(String name, Map<String, RememberedItem> memory, bool bnDigits, bool bnText) {
    final key = ItemMemory.key(name);
    final m = key == null ? null : memory[key];
    if (m == null) return name;
    return '$name · ${formatQuantity(m.quantity, bengaliDigits: bnDigits)} ${Catalog.unitLabel(m.unit, bnText)}';
  }
}

/// Names of the items still waiting on [products].
Iterable<String> waitingNames(List<Product> products) => [for (final p in products) if (!p.isPurchased) p.name];
