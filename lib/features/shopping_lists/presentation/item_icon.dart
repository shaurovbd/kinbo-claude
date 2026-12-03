import 'package:flutter/material.dart';

import '../domain/item_icons.dart';

/// The item's picture, or its category's symbol when there is no picture.
class ItemIcon extends StatelessWidget {
  const ItemIcon({super.key, required this.name, this.categoryId, this.iconKey, this.size = 36, this.faded = false});

  final String name;

  /// A chosen picture, or "none"; see ItemIcons.resolve.
  final String? iconKey;
  final String? categoryId;
  final double size;

  /// Bought items: lighter, like their text.
  final bool faded;

  static const _categoryIcons = <String, IconData>{
    'grocery': Icons.shopping_basket_outlined,
    'vegetables': Icons.eco_outlined,
    'fruits': Icons.spa_outlined,
    'fish_meat': Icons.set_meal_outlined,
    'dairy_eggs': Icons.egg_outlined,
    'spices': Icons.whatshot_outlined,
    'household': Icons.cleaning_services_outlined,
    'personal_care': Icons.soap_outlined,
    'electronics': Icons.electrical_services_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final asset = ItemIcons.resolve(name, iconKey: iconKey);
    final fallback = Container(
      width: size,
      height: size,
      decoration: BoxDecoration(color: scheme.surfaceContainerHighest, shape: BoxShape.circle),
      child: Icon(_categoryIcons[categoryId] ?? Icons.shopping_bag_outlined, size: size * 0.55, color: scheme.onSurfaceVariant),
    );
    final Widget icon = asset == null
        ? fallback
        : Image.asset(
            asset,
            width: size,
            height: size,
            fit: BoxFit.contain,
            // Decode at the shown size, not the file's 144 px.
            cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).round(),
            errorBuilder: (_, __, ___) => fallback,
          );
    return ExcludeSemantics(child: faded ? Opacity(opacity: 0.45, child: icon) : icon);
  }
}
