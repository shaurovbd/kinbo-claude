import 'package:kinbo/core/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/features/shopping_lists/domain/quick_parser.dart';

void main() {
  test('Bangla: "২ কেজি চাল"', () {
    final d = QuickParser.parse('২ কেজি চাল');
    expect(d.name, 'চাল');
    expect(d.quantity, 2);
    expect(d.unit, 'kg');
    expect(d.categoryId, 'grocery');
  });

  test('Bangla number word: "এক হালি ডিম"', () {
    final d = QuickParser.parse('এক হালি ডিম');
    expect(d.name, 'ডিম');
    expect(d.quantity, 1);
    expect(d.unit, 'hali');
    expect(d.categoryId, 'dairy_eggs');
  });

  test('English with unit stuck to number: "rice 2kg"', () {
    final d = QuickParser.parse('rice 2kg');
    expect(d.name, 'rice');
    expect(d.quantity, 2);
    expect(d.unit, 'kg');
  });

  test('plain name defaults to 1 piece, category other', () {
    final d = QuickParser.parse('ব্যাটারি');
    expect(d.name, 'ব্যাটারি');
    expect(d.quantity, 1);
    expect(d.unit, 'pcs');
    expect(d.categoryId, 'other');
  });

  test('decimal quantity: "১.৫ লিটার দুধ"', () {
    final d = QuickParser.parse('১.৫ লিটার দুধ');
    expect(d.quantity, 1.5);
    expect(d.unit, 'l');
    expect(d.name, 'দুধ');
  });

  test('parseMany splits spoken Bangla on আর / এবং / commas', () {
    final items = QuickParser.parseMany('দুই কেজি চাল আর এক হালি ডিম, ১ লিটার দুধ');
    expect(items.map((d) => d.name).toList(), ['চাল', 'ডিম', 'দুধ']);
    expect(items[0].quantity, 2);
    expect(items[1].unit, 'hali');
    expect(items[2].unit, 'l');
  });

  test('parseMany handles English "and"', () {
    final items = QuickParser.parseMany('rice 2kg and milk');
    expect(items.map((d) => d.name).toList(), ['rice', 'milk']);
  });

  test('parseMany of empty text is empty', () {
    expect(QuickParser.parseMany('  '), isEmpty);
  });

  group('category matches whole words', () {
    test('"ডালিম" is a fruit, not ডাল', () => expect(QuickParser.guessCategory('ডালিম'), 'fruits'));
    test('"toilet paper" is not oil', () => expect(QuickParser.guessCategory('toilet paper'), 'household'));
    test('"eggplant" is not egg', () => expect(QuickParser.guessCategory('eggplant'), 'vegetables'));
    test('"আমড়া" is not আম', () => expect(QuickParser.guessCategory('আমড়া'), 'other'));
    test('Bangla endings still match', () {
      expect(QuickParser.guessCategory('চালের বস্তা'), 'grocery');
      expect(QuickParser.guessCategory('ডিমগুলো'), 'dairy_eggs');
      expect(QuickParser.guessCategory('মাছটা'), 'fish_meat');
      expect(QuickParser.guessCategory('আলুর'), 'vegetables');
    });
    test('English plurals still match', () {
      expect(QuickParser.guessCategory('eggs'), 'dairy_eggs');
      expect(QuickParser.guessCategory('Potatoes'), 'vegetables');
    });
  });

  group('য়, ড়, ঢ় typed either way', () {
    const composed = 'ময়দা'; // ময়দা, single য়
    const decomposed = 'ময়দা'; // ময়দা, য + nukta
    test('category', () {
      expect(QuickParser.guessCategory(composed), 'grocery');
      expect(QuickParser.guessCategory(decomposed), 'grocery');
    });
    test('number word ছয় both ways', () {
      expect(QuickParser.parse('ছয় টা ডিম').quantity, 6);
      expect(QuickParser.parse('ছয় টা ডিম').quantity, 6);
    });
    test('the name keeps what the user typed', () {
      expect(QuickParser.parse('১ কেজি $composed').name, composed);
    });
    test('normalizeBangla maps all three', () {
      expect(normalizeBangla('ড়ঢ়য়'), 'ড়ঢ়য়');
    });
  });

  group('commas inside numbers', () {
    test('"১,২০০ গ্রাম চিনি" is one item of 1200 g', () {
      final items = QuickParser.parseMany('১,২০০ গ্রাম চিনি');
      expect(items, hasLength(1));
      expect(items.single.quantity, 1200);
      expect(items.single.unit, 'g');
      expect(items.single.name, 'চিনি');
    });
    test('Indian grouping and ASCII digits', () {
      expect(QuickParser.parse('1,20,000 g salt').quantity, 120000);
    });
    test('a comma after a number still splits items', () {
      final items = QuickParser.parseMany('চাল ২, ডিম');
      expect(items.map((d) => d.name).toList(), ['চাল', 'ডিম']);
    });
  });

  test('typed list from the phone test: three items', () {
    final items = QuickParser.parseMany('১,২০০ গ্রাম চিনি, ২ কেজি চাল আর ডালিম');
    expect(items.map((d) => d.name).toList(), ['চিনি', 'চাল', 'ডালিম']);
    expect(items[0].quantity, 1200);
    expect(items[0].unit, 'g');
    expect(items[1].quantity, 2);
    expect(items[1].unit, 'kg');
    expect(items[2].categoryId, 'fruits');
  });

  test('a single typed item is unchanged', () {
    final items = QuickParser.parseMany('২ কেজি চাল');
    expect(items, hasLength(1));
    expect(items.single.name, 'চাল');
  });

  group('usual unit when none is typed', () {
    String unit(String text) => QuickParser.parse(text).unit;

    test('by weight, volume, count and packet', () {
      expect(unit('চাল'), 'kg');
      expect(unit('আলু'), 'kg');
      expect(unit('দুধ'), 'l');
      expect(unit('সয়াবিন তেল'), 'l');
      expect(unit('ডিম'), 'hali');
      expect(unit('কলা'), 'dozen');
      expect(unit('পাউরুটি'), 'pack');
      expect(unit('জিরা'), 'g');
      expect(unit('rice'), 'kg');
      expect(unit('eggs'), 'hali');
      expect(unit('milk'), 'l');
    });

    test('powders are grams, even of something sold by the kilo', () {
      expect(unit('মরিচ গুঁড়া'), 'g');
      expect(unit('হলুদ গুঁড়া'), 'g');
      expect(unit('কাঁচা মরিচ'), 'kg');
    });

    test('with endings and in longer names', () {
      expect(unit('চালের'), 'kg');
      expect(unit('মিনিকেট চাল'), 'kg');
      expect(unit('সয়াবিন তেলের বোতল'), 'pcs');
    });

    test('a number without a unit counts pieces for hali and dozen items', () {
      final eggs = QuickParser.parse('৫ ডিম');
      expect(eggs.quantity, 5);
      expect(eggs.unit, 'pcs');
      final rice = QuickParser.parse('২ চাল');
      expect(rice.unit, 'kg');
    });

    test('a typed unit always wins, and unknown items stay pieces', () {
      expect(unit('১ ডজন ডিম'), 'dozen');
      expect(unit('৫০০ গ্রাম চাল'), 'g');
      expect(unit('ব্যাটারি'), 'pcs');
      expect(unit('চা'), 'pack');
      expect(unit('চাদর'), 'pcs');
    });
  });

  test('ginger, onion and garlic are bought by the kg, however they are written', () {
    for (final name in ['আদা', 'পেঁয়াজ', 'পেয়াজ', 'পিঁয়াজ', 'রসুন', 'রশুন', 'ada', 'piyaj', 'peyaj', 'roshun', 'rosun', 'ginger']) {
      final d = QuickParser.parse(name);
      expect((d.quantity, d.unit, d.categoryId), (1, 'kg', 'vegetables'), reason: name);
    }
    expect(QuickParser.parse('dim').unit, 'hali');
    expect(QuickParser.parse('dudh').unit, 'l');
  });
}
