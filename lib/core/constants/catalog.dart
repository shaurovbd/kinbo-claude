/// Built-in categories and units. Custom categories (per user) come later.
class Category {
  const Category(this.id, this.bn, this.en);
  final String id;
  final String bn;
  final String en;

  String label(bool bangla) => bangla ? bn : en;
}

abstract final class Catalog {
  static const categories = <Category>[
    Category('grocery', 'মুদি', 'Grocery'),
    Category('vegetables', 'সবজি', 'Vegetables'),
    Category('fruits', 'ফল', 'Fruits'),
    Category('fish_meat', 'মাছ-মাংস', 'Fish & meat'),
    Category('dairy_eggs', 'দুধ-ডিম', 'Dairy & eggs'),
    Category('spices', 'মসলা', 'Spices'),
    Category('household', 'ঘরোয়া সামগ্রী', 'Household'),
    Category('personal_care', 'ব্যক্তিগত যত্ন', 'Personal care'),
    Category('electronics', 'ইলেকট্রনিক্স', 'Electronics'),
    Category('other', 'অন্যান্য', 'Other'),
  ];

  static Category category(String? id) =>
      categories.firstWhere((c) => c.id == id, orElse: () => categories.last);

  /// Unit id → (Bangla, English).
  static const units = <String, (String, String)>{
    'pcs': ('টি', 'pcs'),
    'kg': ('কেজি', 'kg'),
    'g': ('গ্রাম', 'g'),
    'l': ('লিটার', 'L'),
    'ml': ('মিলি', 'ml'),
    'dozen': ('ডজন', 'dozen'),
    'hali': ('হালি', 'hali'),
    'pack': ('প্যাকেট', 'pack'),
  };

  static String unitLabel(String unit, bool bangla) {
    final u = units[unit];
    if (u == null) return unit;
    return bangla ? u.$1 : u.$2;
  }
}
