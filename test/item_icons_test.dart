import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/shopping_lists/domain/item_icons.dart';
import 'package:kinbo/features/shopping_lists/domain/recipes.dart';

void main() {
  test('every icon has a file and every file is used', () {
    final files = Directory(ItemIcons.folder).listSync().map((f) => f.uri.pathSegments.last).toSet();
    final keys = ItemIcons.names.keys.map((k) => '$k.webp').toSet();
    expect(keys.difference(files), isEmpty, reason: 'missing files');
    expect(files.difference(keys), isEmpty, reason: 'unused files');
  });

  test('no name points to two icons', () {
    final seen = <String, String>{};
    ItemIcons.names.forEach((key, aliases) {
      for (final a in aliases) {
        final other = seen[a.toLowerCase()];
        expect(other, anyOf(isNull, key), reason: '"$a" is both $other and $key');
        seen[a.toLowerCase()] = key;
      }
    });
  });

  test('names find their icon, the most specific one first', () {
    expect(ItemIcons.keyFor('ডিম'), 'eggs');
    expect(ItemIcons.keyFor('Eggs'), 'eggs');
    expect(ItemIcons.keyFor('মিনিকেট চাল'), 'rice');
    expect(ItemIcons.keyFor('চাল ৫ কেজি'), 'rice');
    expect(ItemIcons.keyFor('ইলিশ মাছ'), 'hilsa');
    expect(ItemIcons.keyFor('রুই মাছ'), 'fish');
    expect(ItemIcons.keyFor('পাঙ্গাস মাছ'), 'fish_2');
    expect(ItemIcons.keyFor('মরিচ গুঁড়া'), 'chilli_powder');
    expect(ItemIcons.keyFor('কাঁচা মরিচ'), 'green_chilli');
    expect(ItemIcons.keyFor('টক দই'), 'yogurt');
    expect(ItemIcons.keyFor('কাঁচা কলা'), 'green_banana');
    expect(ItemIcons.keyFor('গুঁড়া সাবান'), 'detergent');
    expect(ItemIcons.keyFor('mustard oil'), 'mustard_oil');
  });

  test('a name inside another word does not match', () {
    expect(ItemIcons.keyFor('চালকুমড়া'), isNull);
    expect(ItemIcons.keyFor('আমড়া'), isNull);
    expect(ItemIcons.keyFor(''), isNull);
    expect(ItemIcons.keyFor('ব্যাটারি'), isNull);
  });

  test('most recipe ingredients have a picture', () {
    final names = Recipes.itemNames(bangla: true).toList();
    final withIcon = names.where((n) => ItemIcons.keyFor(n) != null).length;
    expect(withIcon / names.length, greaterThan(0.6));
  });

  test('a chosen picture wins; "none" shows no picture; unknown keys are ignored', () {
    expect(ItemIcons.resolve('ঝাড়ু', iconKey: 'detergent'), 'assets/items/detergent.webp');
    expect(ItemIcons.resolve('ডিম', iconKey: ItemIcons.none), isNull);
    expect(ItemIcons.resolve('ডিম', iconKey: 'made_up'), 'assets/items/eggs.webp');
    expect(ItemIcons.resolve('ডিম'), 'assets/items/eggs.webp');
    expect(ItemIcons.label('eggs', bangla: true), 'ডিম');
    expect(ItemIcons.label('eggs', bangla: false), 'egg');
    expect(ItemIcons.keyFor('পেয়াজ'), 'onion');
    expect(ItemIcons.keyFor('rosun'), 'garlic');
  });
}
