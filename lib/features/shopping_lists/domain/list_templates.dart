import 'models.dart';

/// One item of a ready-made list.
class TemplateItem {
  const TemplateItem(this.bn, this.en, this.quantity, this.unit, this.categoryId);

  final String bn;
  final String en;
  final num quantity;
  final String unit;
  final String categoryId;

  ProductDraft draft({required bool bangla}) =>
      ProductDraft(name: bangla ? bn : en, quantity: quantity, unit: unit, categoryId: categoryId);
}

/// A ready-made shopping list. Amounts suit a family of four; people
/// untick what they do not need before creating the list.
class ListTemplate {
  const ListTemplate(this.id, this.bn, this.en, this.items);

  final String id;
  final String bn;
  final String en;
  final List<TemplateItem> items;

  String name({required bool bangla}) => bangla ? bn : en;
}

abstract final class ListTemplates {
  static const all = <ListTemplate>[monthly, weekly, ramadan, guests, household];

  static ListTemplate? byId(String id) {
    for (final t in all) {
      if (t.id == id) return t;
    }
    return null;
  }

  static const monthly = ListTemplate('monthly', 'মাসের বাজার', 'Monthly groceries', [
    TemplateItem('চাল', 'Rice', 10, 'kg', 'grocery'),
    TemplateItem('মসুর ডাল', 'Red lentils', 2, 'kg', 'grocery'),
    TemplateItem('সয়াবিন তেল', 'Soybean oil', 5, 'l', 'grocery'),
    TemplateItem('আটা', 'Flour', 2, 'kg', 'grocery'),
    TemplateItem('চিনি', 'Sugar', 2, 'kg', 'grocery'),
    TemplateItem('লবণ', 'Salt', 1, 'kg', 'grocery'),
    TemplateItem('পেঁয়াজ', 'Onions', 3, 'kg', 'vegetables'),
    TemplateItem('রসুন', 'Garlic', 0.5, 'kg', 'vegetables'),
    TemplateItem('আদা', 'Ginger', 0.5, 'kg', 'vegetables'),
    TemplateItem('আলু', 'Potatoes', 5, 'kg', 'vegetables'),
    TemplateItem('হলুদ গুঁড়া', 'Turmeric powder', 200, 'g', 'spices'),
    TemplateItem('মরিচ গুঁড়া', 'Chilli powder', 200, 'g', 'spices'),
    TemplateItem('জিরা', 'Cumin', 100, 'g', 'spices'),
    TemplateItem('চা পাতা', 'Tea leaves', 1, 'pack', 'grocery'),
    TemplateItem('ডিটারজেন্ট', 'Detergent', 1, 'pack', 'household'),
    TemplateItem('সাবান', 'Soap', 4, 'pcs', 'personal_care'),
    TemplateItem('টুথপেস্ট', 'Toothpaste', 1, 'pcs', 'personal_care'),
  ]);

  static const weekly = ListTemplate('weekly', 'সাপ্তাহিক বাজার', 'Weekly groceries', [
    TemplateItem('ডিম', 'Eggs', 3, 'hali', 'dairy_eggs'),
    TemplateItem('দুধ', 'Milk', 2, 'l', 'dairy_eggs'),
    TemplateItem('মুরগি', 'Chicken', 1.5, 'kg', 'fish_meat'),
    TemplateItem('মাছ', 'Fish', 1, 'kg', 'fish_meat'),
    TemplateItem('আলু', 'Potatoes', 2, 'kg', 'vegetables'),
    TemplateItem('পেঁয়াজ', 'Onions', 1, 'kg', 'vegetables'),
    TemplateItem('টমেটো', 'Tomatoes', 1, 'kg', 'vegetables'),
    TemplateItem('কাঁচা মরিচ', 'Green chillies', 250, 'g', 'vegetables'),
    TemplateItem('শাক', 'Leafy greens', 2, 'pcs', 'vegetables'),
    TemplateItem('কলা', 'Bananas', 1, 'dozen', 'fruits'),
    TemplateItem('লেবু', 'Lemons', 1, 'hali', 'fruits'),
    TemplateItem('পাউরুটি', 'Bread', 1, 'pack', 'grocery'),
  ]);

  static const ramadan = ListTemplate('ramadan', 'রমজানের বাজার', 'Ramadan groceries', [
    TemplateItem('ছোলা', 'Chickpeas', 2, 'kg', 'grocery'),
    TemplateItem('খেজুর', 'Dates', 1, 'kg', 'fruits'),
    TemplateItem('মুড়ি', 'Puffed rice', 1, 'kg', 'grocery'),
    TemplateItem('চিড়া', 'Flattened rice', 1, 'kg', 'grocery'),
    TemplateItem('বেসন', 'Gram flour', 1, 'kg', 'grocery'),
    TemplateItem('সয়াবিন তেল', 'Soybean oil', 2, 'l', 'grocery'),
    TemplateItem('চিনি', 'Sugar', 2, 'kg', 'grocery'),
    TemplateItem('পেঁয়াজ', 'Onions', 2, 'kg', 'vegetables'),
    TemplateItem('শসা', 'Cucumbers', 1, 'kg', 'vegetables'),
    TemplateItem('লেবু', 'Lemons', 2, 'hali', 'fruits'),
    TemplateItem('দুধ', 'Milk', 2, 'l', 'dairy_eggs'),
    TemplateItem('ইসবগুলের ভুসি', 'Psyllium husk', 100, 'g', 'grocery'),
  ]);

  static const guests = ListTemplate('guests', 'দাওয়াতের বাজার', 'Hosting guests', [
    TemplateItem('পোলাওর চাল', 'Polao rice', 3, 'kg', 'grocery'),
    TemplateItem('গরুর মাংস', 'Beef', 3, 'kg', 'fish_meat'),
    TemplateItem('মুরগি', 'Chicken', 2, 'kg', 'fish_meat'),
    TemplateItem('ঘি', 'Ghee', 400, 'g', 'dairy_eggs'),
    TemplateItem('পেঁয়াজ', 'Onions', 2, 'kg', 'vegetables'),
    TemplateItem('আদা', 'Ginger', 250, 'g', 'vegetables'),
    TemplateItem('রসুন', 'Garlic', 250, 'g', 'vegetables'),
    TemplateItem('গরম মসলা', 'Garam masala', 100, 'g', 'spices'),
    TemplateItem('দই', 'Yoghurt', 1, 'kg', 'dairy_eggs'),
    TemplateItem('সেমাই', 'Vermicelli', 2, 'pack', 'grocery'),
    TemplateItem('দুধ', 'Milk', 2, 'l', 'dairy_eggs'),
    TemplateItem('কোমল পানীয়', 'Soft drinks', 2, 'l', 'other'),
  ]);

  static const household = ListTemplate('household', 'ঘরের জিনিস', 'Household supplies', [
    TemplateItem('ডিটারজেন্ট', 'Detergent', 1, 'pack', 'household'),
    TemplateItem('ডিশওয়াশ লিকুইড', 'Dishwashing liquid', 1, 'pcs', 'household'),
    TemplateItem('ফ্লোর ক্লিনার', 'Floor cleaner', 1, 'pcs', 'household'),
    TemplateItem('টয়লেট ক্লিনার', 'Toilet cleaner', 1, 'pcs', 'household'),
    TemplateItem('টিস্যু', 'Tissues', 2, 'pack', 'household'),
    TemplateItem('ময়লার ব্যাগ', 'Garbage bags', 1, 'pack', 'household'),
    TemplateItem('সাবান', 'Soap', 4, 'pcs', 'personal_care'),
    TemplateItem('শ্যাম্পু', 'Shampoo', 1, 'pcs', 'personal_care'),
    TemplateItem('টুথপেস্ট', 'Toothpaste', 2, 'pcs', 'personal_care'),
    TemplateItem('টুথব্রাশ', 'Toothbrushes', 2, 'pcs', 'personal_care'),
  ]);
}
