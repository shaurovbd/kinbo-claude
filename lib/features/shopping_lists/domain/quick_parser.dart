import '../../../core/utils/formatters.dart';
import 'models.dart';

/// Turns quick-add text like "২ কেজি চাল", "rice 2kg" or "এক হালি ডিম" into a
/// [ProductDraft]. Anything it does not understand stays in the name.
abstract final class QuickParser {
  static const _unitWords = <String, String>{
    'কেজি': 'kg', 'kg': 'kg', 'কিলো': 'kg',
    'গ্রাম': 'g', 'g': 'g', 'gm': 'g', 'gram': 'g',
    'লিটার': 'l', 'l': 'l', 'ltr': 'l', 'litre': 'l', 'liter': 'l',
    'মিলি': 'ml', 'ml': 'ml',
    'টি': 'pcs', 'টা': 'pcs', 'পিস': 'pcs', 'pcs': 'pcs', 'pc': 'pcs',
    'ডজন': 'dozen', 'dozen': 'dozen',
    'হালি': 'hali', 'hali': 'hali',
    'প্যাকেট': 'pack', 'pack': 'pack', 'packet': 'pack',
  };

  static const _numberWords = <String, num>{
    'এক': 1, 'দুই': 2, 'তিন': 3, 'চার': 4, 'পাঁচ': 5, 'ছয়': 6, 'সাত': 7, 'আট': 8, 'নয়': 9, 'দশ': 10,
    'আধা': 0.5, 'হাফ': 0.5, 'half': 0.5,
    'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5,
  };

  /// Common items → category. Small on purpose; users can always change it.
  static const _categoryHints = <String, String>{
    'চাল': 'grocery', 'ডাল': 'grocery', 'তেল': 'grocery', 'আটা': 'grocery', 'ময়দা': 'grocery', 'চিনি': 'grocery', 'লবণ': 'grocery',
    'rice': 'grocery', 'oil': 'grocery', 'sugar': 'grocery', 'salt': 'grocery', 'flour': 'grocery', 'lentil': 'grocery',
    'আলু': 'vegetables', 'পেঁয়াজ': 'vegetables', 'রসুন': 'vegetables', 'টমেটো': 'vegetables', 'বেগুন': 'vegetables', 'শাক': 'vegetables', 'মরিচ': 'vegetables',
    'potato': 'vegetables', 'onion': 'vegetables', 'garlic': 'vegetables', 'tomato': 'vegetables',
    'কলা': 'fruits', 'আপেল': 'fruits', 'আম': 'fruits', 'পেয়ারা': 'fruits', 'banana': 'fruits', 'apple': 'fruits', 'mango': 'fruits',
    'মাছ': 'fish_meat', 'মুরগি': 'fish_meat', 'গরু': 'fish_meat', 'খাসি': 'fish_meat', 'fish': 'fish_meat', 'chicken': 'fish_meat', 'beef': 'fish_meat',
    'ডিম': 'dairy_eggs', 'দুধ': 'dairy_eggs', 'দই': 'dairy_eggs', 'egg': 'dairy_eggs', 'milk': 'dairy_eggs',
    'হলুদ': 'spices', 'জিরা': 'spices', 'মসলা': 'spices',
    'সাবান': 'personal_care', 'শ্যাম্পু': 'personal_care', 'টুথপেস্ট': 'personal_care', 'soap': 'personal_care', 'shampoo': 'personal_care',
    'ডিটারজেন্ট': 'household', 'টিস্যু': 'household', 'detergent': 'household', 'tissue': 'household',
  };

  static String guessCategory(String name) {
    final lower = name.toLowerCase();
    for (final e in _categoryHints.entries) {
      if (lower.contains(e.key)) return e.value;
    }
    return 'other';
  }

  static ProductDraft parse(String input) {
    final tokens = toAsciiDigits(input.trim())
        .replaceAllMapped(RegExp(r'(\d)([a-zA-Zঀ-৿])'), (m) => '${m[1]} ${m[2]}')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    num? quantity;
    String? unit;
    final nameParts = <String>[];
    for (final token in tokens) {
      final lower = token.toLowerCase();
      final asNumber = num.tryParse(lower);
      if (quantity == null && asNumber != null) {
        quantity = asNumber;
      } else if (quantity == null && _numberWords.containsKey(lower)) {
        quantity = _numberWords[lower];
      } else if (unit == null && _unitWords.containsKey(lower)) {
        unit = _unitWords[lower];
      } else {
        nameParts.add(token);
      }
    }
    final name = nameParts.join(' ');
    return ProductDraft(
      name: name.isEmpty ? input.trim() : name,
      quantity: quantity ?? 1,
      unit: unit ?? 'pcs',
      categoryId: guessCategory(name),
    );
  }

  /// Splits speech or text with several items — "দুই কেজি চাল আর এক হালি
  /// ডিম", "rice, eggs and milk" — and parses each part.
  static List<ProductDraft> parseMany(String input) {
    final joined = input.replaceAllMapped(
      RegExp(r'(^|\s)(আর|এবং|ও|and)(?=\s|$)', caseSensitive: false),
      (m) => '${m[1]},',
    );
    return joined
        .split(RegExp(r'[,،।;\n]+'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty)
        .map(parse)
        .toList();
  }
}
