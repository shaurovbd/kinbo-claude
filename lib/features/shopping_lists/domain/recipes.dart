import 'list_templates.dart';
import 'models.dart';

/// A dish and what it takes, for [serves] people. Amounts are a usual home
/// recipe; people untick what they already have before adding.
class Recipe {
  const Recipe(this.id, this.bn, this.en, this.items, {this.serves = 4});

  final String id;
  final String bn;
  final String en;
  final int serves;
  final List<TemplateItem> items;

  String name({required bool bangla}) => bangla ? bn : en;

  /// The ingredients for [people], rounded to amounts a shop sells.
  List<ProductDraft> drafts({required bool bangla, required int people}) => [
        for (final i in items)
          ProductDraft(
            name: bangla ? i.bn : i.en,
            quantity: scaleQuantity(i.quantity, i.unit, people / serves),
            unit: i.unit,
            categoryId: i.categoryId,
          ),
      ];
}

/// [quantity] times [factor], rounded up to a step that fits the unit:
/// quarter kilos and litres, 25 or 50 grams and millilitres, whole pieces.
num scaleQuantity(num quantity, String unit, double factor) {
  final exact = quantity * factor;
  num step;
  switch (unit) {
    case 'kg' || 'l':
      step = 0.25;
    case 'g' || 'ml':
      step = exact < 100 ? 25 : 50;
    default:
      step = 1;
  }
  final rounded = (exact / step - 1e-9).ceil() * step;
  final result = rounded < step ? step : rounded;
  // Keep 1.5 as 1.5 and 2.0 as 2.
  return result == result.roundToDouble() ? result.toInt() : double.parse(result.toStringAsFixed(2));
}

abstract final class Recipes {
  static const all = <Recipe>[
    chickenBiryani, kacchi, bhunaKhichuri, polao, chickenRoast, beefBhuna, chickenCurry, shorsheIlish,
    dal, haleem, payesh, shemai, iftar, noodles,
  ];

  static Recipe? byId(String id) {
    for (final r in all) {
      if (r.id == id) return r;
    }
    return null;
  }

  static const chickenBiryani = Recipe('chicken_biryani', 'মুরগির বিরিয়ানি', 'Chicken biryani', [
    TemplateItem('বাসমতি চাল', 'Basmati rice', 1, 'kg', 'grocery'),
    TemplateItem('মুরগি', 'Chicken', 1.5, 'kg', 'fish_meat'),
    TemplateItem('পেঁয়াজ', 'Onions', 0.5, 'kg', 'vegetables'),
    TemplateItem('টক দই', 'Yoghurt', 250, 'g', 'dairy_eggs'),
    TemplateItem('আদা', 'Ginger', 100, 'g', 'vegetables'),
    TemplateItem('রসুন', 'Garlic', 100, 'g', 'vegetables'),
    TemplateItem('ঘি', 'Ghee', 100, 'g', 'dairy_eggs'),
    TemplateItem('সয়াবিন তেল', 'Soybean oil', 0.25, 'l', 'grocery'),
    TemplateItem('বিরিয়ানি মসলা', 'Biryani masala', 1, 'pack', 'spices'),
    TemplateItem('আলু', 'Potatoes', 0.5, 'kg', 'vegetables'),
    TemplateItem('কাঁচা মরিচ', 'Green chillies', 50, 'g', 'vegetables'),
  ]);

  static const kacchi = Recipe('kacchi', 'কাচ্চি বিরিয়ানি', 'Kacchi biryani', [
    TemplateItem('বাসমতি চাল', 'Basmati rice', 1, 'kg', 'grocery'),
    TemplateItem('খাসির মাংস', 'Mutton', 1.5, 'kg', 'fish_meat'),
    TemplateItem('টক দই', 'Yoghurt', 250, 'g', 'dairy_eggs'),
    TemplateItem('পেঁয়াজ', 'Onions', 0.5, 'kg', 'vegetables'),
    TemplateItem('আলু', 'Potatoes', 0.5, 'kg', 'vegetables'),
    TemplateItem('ঘি', 'Ghee', 200, 'g', 'dairy_eggs'),
    TemplateItem('আদা', 'Ginger', 100, 'g', 'vegetables'),
    TemplateItem('রসুন', 'Garlic', 100, 'g', 'vegetables'),
    TemplateItem('কাচ্চি মসলা', 'Kacchi masala', 1, 'pack', 'spices'),
    TemplateItem('দুধ', 'Milk', 0.25, 'l', 'dairy_eggs'),
  ]);

  static const bhunaKhichuri = Recipe('bhuna_khichuri', 'ভুনা খিচুড়ি', 'Bhuna khichuri', [
    TemplateItem('পোলাওর চাল', 'Polao rice', 0.5, 'kg', 'grocery'),
    TemplateItem('মুগ ডাল', 'Mung dal', 250, 'g', 'grocery'),
    TemplateItem('পেঁয়াজ', 'Onions', 250, 'g', 'vegetables'),
    TemplateItem('আদা', 'Ginger', 50, 'g', 'vegetables'),
    TemplateItem('রসুন', 'Garlic', 50, 'g', 'vegetables'),
    TemplateItem('ঘি', 'Ghee', 50, 'g', 'dairy_eggs'),
    TemplateItem('কাঁচা মরিচ', 'Green chillies', 50, 'g', 'vegetables'),
    TemplateItem('হলুদ গুঁড়া', 'Turmeric powder', 25, 'g', 'spices'),
    TemplateItem('ডিম', 'Eggs', 1, 'hali', 'dairy_eggs'),
  ]);

  static const polao = Recipe('polao', 'পোলাও', 'Polao', [
    TemplateItem('পোলাওর চাল', 'Polao rice', 0.5, 'kg', 'grocery'),
    TemplateItem('ঘি', 'Ghee', 100, 'g', 'dairy_eggs'),
    TemplateItem('পেঁয়াজ', 'Onions', 250, 'g', 'vegetables'),
    TemplateItem('গরম মসলা', 'Garam masala', 25, 'g', 'spices'),
    TemplateItem('দুধ', 'Milk', 0.25, 'l', 'dairy_eggs'),
    TemplateItem('কিশমিশ', 'Raisins', 50, 'g', 'grocery'),
  ]);

  static const chickenRoast = Recipe('chicken_roast', 'মুরগির রোস্ট', 'Chicken roast', [
    TemplateItem('মুরগি', 'Chicken', 4, 'pcs', 'fish_meat'),
    TemplateItem('টক দই', 'Yoghurt', 250, 'g', 'dairy_eggs'),
    TemplateItem('পেঁয়াজ', 'Onions', 0.5, 'kg', 'vegetables'),
    TemplateItem('ঘি', 'Ghee', 100, 'g', 'dairy_eggs'),
    TemplateItem('আদা', 'Ginger', 50, 'g', 'vegetables'),
    TemplateItem('রসুন', 'Garlic', 50, 'g', 'vegetables'),
    TemplateItem('রোস্ট মসলা', 'Roast masala', 1, 'pack', 'spices'),
    TemplateItem('চিনি', 'Sugar', 100, 'g', 'grocery'),
  ]);

  static const beefBhuna = Recipe('beef_bhuna', 'গরুর মাংস ভুনা', 'Beef bhuna', [
    TemplateItem('গরুর মাংস', 'Beef', 1, 'kg', 'fish_meat'),
    TemplateItem('পেঁয়াজ', 'Onions', 0.5, 'kg', 'vegetables'),
    TemplateItem('আদা', 'Ginger', 100, 'g', 'vegetables'),
    TemplateItem('রসুন', 'Garlic', 100, 'g', 'vegetables'),
    TemplateItem('মরিচ গুঁড়া', 'Chilli powder', 50, 'g', 'spices'),
    TemplateItem('হলুদ গুঁড়া', 'Turmeric powder', 25, 'g', 'spices'),
    TemplateItem('গরম মসলা', 'Garam masala', 25, 'g', 'spices'),
    TemplateItem('সয়াবিন তেল', 'Soybean oil', 0.25, 'l', 'grocery'),
  ]);

  static const chickenCurry = Recipe('chicken_curry', 'মুরগির ঝোল', 'Chicken curry', [
    TemplateItem('মুরগি', 'Chicken', 1, 'kg', 'fish_meat'),
    TemplateItem('আলু', 'Potatoes', 0.5, 'kg', 'vegetables'),
    TemplateItem('পেঁয়াজ', 'Onions', 250, 'g', 'vegetables'),
    TemplateItem('আদা', 'Ginger', 50, 'g', 'vegetables'),
    TemplateItem('রসুন', 'Garlic', 50, 'g', 'vegetables'),
    TemplateItem('মরিচ গুঁড়া', 'Chilli powder', 25, 'g', 'spices'),
    TemplateItem('হলুদ গুঁড়া', 'Turmeric powder', 25, 'g', 'spices'),
    TemplateItem('জিরা', 'Cumin', 25, 'g', 'spices'),
  ]);

  static const shorsheIlish = Recipe('shorshe_ilish', 'সর্ষে ইলিশ', 'Hilsa in mustard', [
    TemplateItem('ইলিশ মাছ', 'Hilsa', 1, 'pcs', 'fish_meat'),
    TemplateItem('সরিষা', 'Mustard seeds', 100, 'g', 'spices'),
    TemplateItem('সরিষার তেল', 'Mustard oil', 0.25, 'l', 'grocery'),
    TemplateItem('কাঁচা মরিচ', 'Green chillies', 50, 'g', 'vegetables'),
    TemplateItem('হলুদ গুঁড়া', 'Turmeric powder', 25, 'g', 'spices'),
  ]);

  static const dal = Recipe('dal', 'ডাল', 'Lentil soup', [
    TemplateItem('মসুর ডাল', 'Red lentils', 250, 'g', 'grocery'),
    TemplateItem('পেঁয়াজ', 'Onions', 100, 'g', 'vegetables'),
    TemplateItem('রসুন', 'Garlic', 50, 'g', 'vegetables'),
    TemplateItem('কাঁচা মরিচ', 'Green chillies', 25, 'g', 'vegetables'),
    TemplateItem('হলুদ গুঁড়া', 'Turmeric powder', 25, 'g', 'spices'),
  ]);

  static const haleem = Recipe('haleem', 'হালিম', 'Haleem', [
    TemplateItem('হালিম মিক্স', 'Haleem mix', 1, 'pack', 'grocery'),
    TemplateItem('গরুর মাংস', 'Beef', 0.5, 'kg', 'fish_meat'),
    TemplateItem('পেঁয়াজ', 'Onions', 250, 'g', 'vegetables'),
    TemplateItem('আদা', 'Ginger', 50, 'g', 'vegetables'),
    TemplateItem('রসুন', 'Garlic', 50, 'g', 'vegetables'),
    TemplateItem('লেবু', 'Lemons', 1, 'hali', 'fruits'),
    TemplateItem('ধনেপাতা', 'Coriander leaves', 1, 'pcs', 'vegetables'),
  ]);

  static const payesh = Recipe('payesh', 'পায়েস', 'Rice pudding', [
    TemplateItem('দুধ', 'Milk', 1, 'l', 'dairy_eggs'),
    TemplateItem('পোলাওর চাল', 'Polao rice', 100, 'g', 'grocery'),
    TemplateItem('চিনি', 'Sugar', 200, 'g', 'grocery'),
    TemplateItem('এলাচ', 'Cardamom', 25, 'g', 'spices'),
    TemplateItem('কিশমিশ', 'Raisins', 50, 'g', 'grocery'),
  ]);

  static const shemai = Recipe('shemai', 'সেমাই', 'Sweet vermicelli', [
    TemplateItem('সেমাই', 'Vermicelli', 1, 'pack', 'grocery'),
    TemplateItem('দুধ', 'Milk', 1, 'l', 'dairy_eggs'),
    TemplateItem('চিনি', 'Sugar', 200, 'g', 'grocery'),
    TemplateItem('ঘি', 'Ghee', 50, 'g', 'dairy_eggs'),
    TemplateItem('এলাচ', 'Cardamom', 25, 'g', 'spices'),
  ]);

  static const iftar = Recipe('iftar', 'ইফতার (ছোলা, পিঁয়াজু, বেগুনি)', 'Iftar (chickpeas, fritters)', [
    TemplateItem('ছোলা', 'Chickpeas', 250, 'g', 'grocery'),
    TemplateItem('বেসন', 'Gram flour', 250, 'g', 'grocery'),
    TemplateItem('বেগুন', 'Aubergine', 250, 'g', 'vegetables'),
    TemplateItem('পেঁয়াজ', 'Onions', 250, 'g', 'vegetables'),
    TemplateItem('সয়াবিন তেল', 'Soybean oil', 0.5, 'l', 'grocery'),
    TemplateItem('খেজুর', 'Dates', 250, 'g', 'fruits'),
    TemplateItem('মুড়ি', 'Puffed rice', 250, 'g', 'grocery'),
  ]);

  static const noodles = Recipe('noodles', 'নুডলস', 'Noodles', [
    TemplateItem('নুডলস', 'Noodles', 2, 'pack', 'grocery'),
    TemplateItem('ডিম', 'Eggs', 1, 'hali', 'dairy_eggs'),
    TemplateItem('গাজর', 'Carrots', 250, 'g', 'vegetables'),
    TemplateItem('পেঁয়াজ', 'Onions', 100, 'g', 'vegetables'),
    TemplateItem('সয়া সস', 'Soy sauce', 1, 'pcs', 'grocery'),
  ]);

  /// Every item name in the recipes and templates, for typing suggestions.
  static Iterable<String> itemNames({required bool bangla}) sync* {
    final seen = <String>{};
    for (final list in [for (final r in all) r.items, for (final t in ListTemplates.all) t.items]) {
      for (final i in list) {
        final n = bangla ? i.bn : i.en;
        if (seen.add(n)) yield n;
      }
    }
  }
}
