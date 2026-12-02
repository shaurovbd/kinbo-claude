import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/core/constants/catalog.dart';
import 'package:kinbo/features/shopping_lists/domain/list_templates.dart';
import 'package:kinbo/features/shopping_lists/domain/quick_parser.dart';

void main() {
  test('every template is complete and uses known units and categories', () {
    final ids = <String>{};
    for (final t in ListTemplates.all) {
      expect(ids.add(t.id), isTrue, reason: 'duplicate id ${t.id}');
      expect(t.bn, isNotEmpty);
      expect(t.en, isNotEmpty);
      expect(t.bn.length, lessThanOrEqualTo(80));
      expect(t.items, isNotEmpty);
      for (final i in t.items) {
        expect(Catalog.units.containsKey(i.unit), isTrue, reason: '${t.id}: ${i.bn} unit ${i.unit}');
        expect(Catalog.categories.any((c) => c.id == i.categoryId), isTrue, reason: '${t.id}: ${i.bn}');
        expect(i.quantity, greaterThan(0));
        expect(i.bn.length, lessThanOrEqualTo(100));
      }
    }
    expect(ListTemplates.byId('weekly'), same(ListTemplates.weekly));
    expect(ListTemplates.byId('nope'), isNull);
  });

  test('a template item becomes a draft in the chosen language', () {
    final eggs = ListTemplates.weekly.items.first;
    final bn = eggs.draft(bangla: true);
    expect(bn.name, 'ডিম');
    expect(bn.quantity, 3);
    expect(bn.unit, 'hali');
    expect(eggs.draft(bangla: false).name, 'Eggs');
  });

  test('template units agree with what typing the name would give', () {
    // Not a rule, but a big disagreement usually means a typo in one of them.
    for (final t in ListTemplates.all) {
      for (final i in t.items) {
        final typed = QuickParser.unitFor(i.bn);
        if (typed == 'pcs') continue;
        expect({i.unit, typed}.length == 1 || {i.unit, typed}.containsAll({'kg', 'g'}), isTrue,
            reason: '${t.id}: ${i.bn} is ${i.unit}, typing gives $typed');
      }
    }
  });
}
