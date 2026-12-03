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
    'ডালিম': 'fruits', 'বেদানা': 'fruits', 'eggplant': 'vegetables', 'toilet': 'household',
    'আলু': 'vegetables', 'পেঁয়াজ': 'vegetables', 'রসুন': 'vegetables', 'টমেটো': 'vegetables', 'বেগুন': 'vegetables', 'শাক': 'vegetables', 'মরিচ': 'vegetables',
    'potato': 'vegetables', 'onion': 'vegetables', 'garlic': 'vegetables', 'tomato': 'vegetables',
    'কলা': 'fruits', 'আপেল': 'fruits', 'আম': 'fruits', 'পেয়ারা': 'fruits', 'banana': 'fruits', 'apple': 'fruits', 'mango': 'fruits',
    'মাছ': 'fish_meat', 'মুরগি': 'fish_meat', 'গরু': 'fish_meat', 'খাসি': 'fish_meat', 'fish': 'fish_meat', 'chicken': 'fish_meat', 'beef': 'fish_meat',
    'ডিম': 'dairy_eggs', 'দুধ': 'dairy_eggs', 'দই': 'dairy_eggs', 'egg': 'dairy_eggs', 'milk': 'dairy_eggs',
    'হলুদ': 'spices', 'জিরা': 'spices', 'মসলা': 'spices',
    'সাবান': 'personal_care', 'শ্যাম্পু': 'personal_care', 'টুথপেস্ট': 'personal_care', 'soap': 'personal_care', 'shampoo': 'personal_care',
    'ডিটারজেন্ট': 'household', 'টিস্যু': 'household', 'detergent': 'household', 'tissue': 'household',
    // Other spellings and Banglish
    'পেয়াজ': 'vegetables', 'পিঁয়াজ': 'vegetables', 'পিয়াজ': 'vegetables', 'রশুন': 'vegetables', 'আদা': 'vegetables', 'piyaj': 'vegetables', 'peyaj': 'vegetables', 'pyaj': 'vegetables', 'piaj': 'vegetables', 'roshun': 'vegetables', 'rosun': 'vegetables', 'rasun': 'vegetables', 'ada': 'vegetables', 'alu': 'vegetables', 'aloo': 'vegetables', 'begun': 'vegetables', 'morich': 'vegetables', 'gajor': 'vegetables', 'potol': 'vegetables', 'korola': 'vegetables', 'shosha': 'vegetables', 'ginger': 'vegetables', 'chal': 'grocery', 'chaal': 'grocery', 'dal': 'grocery', 'daal': 'grocery', 'tel': 'grocery', 'atta': 'grocery', 'chini': 'grocery', 'lobon': 'grocery', 'chola': 'grocery', 'muri': 'grocery', 'chira': 'grocery', 'dim': 'dairy_eggs', 'dudh': 'dairy_eggs', 'mach': 'fish_meat', 'maach': 'fish_meat', 'murgi': 'fish_meat', 'mangsho': 'fish_meat', 'kola': 'fruits',
  };

  /// How each item is usually bought in Bangladesh, used when no unit was
  /// typed: চাল → kg, দুধ → litre, ডিম → hali. Units missing here stay pcs.
  static const _unitHints = <String, String>{
    // kg
    'চাল': 'kg', 'ডাল': 'kg', 'আটা': 'kg', 'ময়দা': 'kg', 'চিনি': 'kg', 'লবণ': 'kg', 'সুজি': 'kg', 'বেসন': 'kg',
    'ছোলা': 'kg', 'মুড়ি': 'kg', 'চিড়া': 'kg', 'খেজুর': 'kg', 'গুড়': 'kg',
    'আলু': 'kg', 'পেঁয়াজ': 'kg', 'রসুন': 'kg', 'আদা': 'kg', 'টমেটো': 'kg', 'বেগুন': 'kg', 'শসা': 'kg', 'গাজর': 'kg',
    'পটল': 'kg', 'ঢেঁড়স': 'kg', 'করলা': 'kg', 'মরিচ': 'kg', 'সবজি': 'kg',
    'মাছ': 'kg', 'চিংড়ি': 'kg', 'মুরগি': 'kg', 'মাংস': 'kg', 'গরু': 'kg', 'খাসি': 'kg', 'দই': 'kg', 'আপেল': 'kg',
    'আঙ্গুর': 'kg', 'মাল্টা': 'kg', 'আম': 'kg', 'পেয়ারা': 'kg', 'ডালিম': 'kg', 'বেদানা': 'kg',
    'rice': 'kg', 'lentil': 'kg', 'dal': 'kg', 'flour': 'kg', 'sugar': 'kg', 'salt': 'kg', 'potato': 'kg', 'onion': 'kg',
    'garlic': 'kg', 'ginger': 'kg', 'tomato': 'kg', 'chicken': 'kg', 'beef': 'kg', 'mutton': 'kg', 'fish': 'kg',
    'apple': 'kg', 'mango': 'kg', 'grape': 'kg',
    // litre
    'দুধ': 'l', 'তেল': 'l', 'পানি': 'l', 'কোক': 'l', 'milk': 'l', 'oil': 'l', 'water': 'l',
    // gram: spices and powders are bought in small amounts
    'হলুদ': 'g', 'জিরা': 'g', 'ধনিয়া': 'g', 'এলাচ': 'g', 'দারুচিনি': 'g', 'লবঙ্গ': 'g', 'মসলা': 'g', 'গুঁড়া': 'g',
    'গুড়া': 'g', 'ঘি': 'g', 'turmeric': 'g', 'cumin': 'g', 'spice': 'g', 'powder': 'g', 'ghee': 'g',
    // hali / dozen
    'ডিম': 'hali', 'লেবু': 'hali', 'egg': 'hali', 'lemon': 'hali', 'কলা': 'dozen', 'banana': 'dozen',
    // packet
    'পাউরুটি': 'pack', 'বিস্কুট': 'pack', 'নুডলস': 'pack', 'সেমাই': 'pack', 'চানাচুর': 'pack', 'চা': 'pack',
    'ডিটারজেন্ট': 'pack', 'টিস্যু': 'pack', 'bread': 'pack', 'biscuit': 'pack', 'noodles': 'pack', 'tea': 'pack',
    'detergent': 'pack', 'tissue': 'pack',
    // pieces, so a longer name like "সয়াবিন তেলের বোতল" or "ডিমের ট্রে" stays countable
    'বোতল': 'pcs', 'ট্রে': 'pcs', 'বক্স': 'pcs', 'bottle': 'pcs', 'tray': 'pcs', 'box': 'pcs',
    // Other spellings and Banglish
    'পেয়াজ': 'kg', 'পিঁয়াজ': 'kg', 'পিয়াজ': 'kg', 'রশুন': 'kg', 'piyaj': 'kg', 'peyaj': 'kg', 'pyaj': 'kg', 'piaj': 'kg', 'roshun': 'kg', 'rosun': 'kg', 'rasun': 'kg', 'ada': 'kg', 'alu': 'kg', 'aloo': 'kg', 'begun': 'kg', 'morich': 'kg', 'gajor': 'kg', 'potol': 'kg', 'korola': 'kg', 'shosha': 'kg', 'chal': 'kg', 'chaal': 'kg', 'daal': 'kg', 'atta': 'kg', 'chini': 'kg', 'mach': 'kg', 'maach': 'kg', 'murgi': 'kg', 'mangsho': 'kg', 'gorur': 'kg', 'khashi': 'kg', 'chola': 'kg', 'muri': 'kg', 'chira': 'kg', 'dudh': 'l', 'tel': 'l', 'dim': 'hali', 'lebu': 'hali', 'kola': 'dozen',
  };

  /// Units that mean a fixed count (4 or 12). "৫ ডিম" is five eggs, not five
  /// hali, so these apply only when no number was typed either.
  static const countUnits = {'hali', 'dozen'};

  /// Endings Bangla adds to a noun: চালের, ডিমগুলো, মাছটা, আলুর, তেলে...
  static const _bnSuffixes = [
    'র', 'ের', 'এর', 'য়ের', 'টা', 'টি', 'টুকু', 'গুলো', 'গুলি', 'গুলা', 'সহ', 'ে', 'তে', 'দের', 'কে', 'ও',
  ];

  static final _numbers = {for (final e in _numberWords.entries) normalizeBangla(e.key): e.value};
  static final _units = {for (final e in _unitWords.entries) normalizeBangla(e.key): e.value};
  static final _hints = {for (final e in _categoryHints.entries) normalizeBangla(e.key): e.value};
  static final _unitsByItem = {for (final e in _unitHints.entries) normalizeBangla(e.key): e.value};
  static final _suffixes = _bnSuffixes.map(normalizeBangla).toList();

  /// Matches whole words, so "ডালিম" is not "ডাল", "eggplant" is not "egg"
  /// and "toilet paper" is not "oil". A Bangla word may carry an ending
  /// (চালের → চাল); an English one may be plural (eggs → egg).
  static String guessCategory(String name) => _match(name, _hints) ?? 'other';

  /// The usual unit for [name], or pcs. With [quantityGiven], hali and dozen
  /// give way to pcs ("৫ ডিম" = 5 eggs).
  static String unitFor(String name, {bool quantityGiven = false}) {
    // "মরিচ গুঁড়া" is a powder, not fresh chillies: the word that decides the
    // unit is the last one that has one.
    final words = _words(name).toList().reversed.join(' ');
    final unit = _match(words, _unitsByItem) ?? 'pcs';
    return quantityGiven && countUnits.contains(unit) ? 'pcs' : unit;
  }

  static Iterable<String> _words(String text) => normalizeBangla(text.toLowerCase())
      .split(RegExp(r'[\s,.;:!?()/\-।]+'))
      .where((w) => w.isNotEmpty);

  /// Whole-word lookup; see [guessCategory].
  static String? _match(String name, Map<String, String> hints) {
    final words = _words(name);
    for (final word in words) {
      final direct = hints[word];
      if (direct != null) return direct;
    }
    for (final word in words) {
      for (final e in hints.entries) {
        final key = e.key;
        if (word.length <= key.length || !word.startsWith(key)) continue;
        final rest = word.substring(key.length);
        final isBangla = key.codeUnitAt(0) >= 0x0980 && key.codeUnitAt(0) <= 0x09FF;
        if (isBangla ? _suffixes.contains(rest) : (rest == 's' || rest == 'es')) return e.value;
      }
    }
    return null;
  }

  static ProductDraft parse(String input) => parseDetailed(input).draft;

  /// Like [parse], and says whether an amount and a unit were typed, so
  /// remembered ones can fill in only what was left out.
  static ({ProductDraft draft, bool hadQuantity, bool hadUnit}) parseDetailed(String input) {
    final tokens = toAsciiDigits(input.trim())
        // "1,200" and "1,20,000" are one number each.
        .replaceAllMapped(RegExp(r'(\d),(?=\d)'), (m) => m[1]!)
        .replaceAllMapped(RegExp(r'(\d)([a-zA-Zঀ-৿])'), (m) => '${m[1]} ${m[2]}')
        .split(RegExp(r'\s+'))
        .where((t) => t.isNotEmpty)
        .toList();
    num? quantity;
    String? unit;
    final nameParts = <String>[];
    for (final token in tokens) {
      // Matching ignores how য়/ড়/ঢ় were typed; the name keeps the user's text.
      final lower = normalizeBangla(token.toLowerCase());
      final asNumber = num.tryParse(lower);
      if (quantity == null && asNumber != null) {
        quantity = asNumber;
      } else if (quantity == null && _numbers.containsKey(lower)) {
        quantity = _numbers[lower];
      } else if (unit == null && _units.containsKey(lower)) {
        unit = _units[lower];
      } else {
        nameParts.add(token);
      }
    }
    final name = nameParts.join(' ');
    return (
      draft: ProductDraft(
        name: name.isEmpty ? input.trim() : name,
        quantity: quantity ?? 1,
        unit: unit ?? unitFor(name, quantityGiven: quantity != null),
        categoryId: guessCategory(name),
      ),
      hadQuantity: quantity != null,
      hadUnit: unit != null,
    );
  }

  /// Splits speech or text with several items — "দুই কেজি চাল আর এক হালি
  /// ডিম", "rice, eggs and milk" — and parses each part.
  static List<ProductDraft> parseMany(String input) => [for (final p in _parts(input)) parse(p)];

  /// [parseMany] with [parseDetailed]'s flags.
  static List<({ProductDraft draft, bool hadQuantity, bool hadUnit})> parseManyDetailed(String input) =>
      [for (final p in _parts(input)) parseDetailed(p)];

  /// Cleans a list pasted from WhatsApp, Messenger or notes, one item per
  /// line, before [parseMany]: drops chat headers ("[10:15, 03/12] মা: "),
  /// bullets, numbering ("১।", "2.", "(৩)"), emoji, and heading lines such
  /// as "বাজারের লিস্ট:". "আলু - ২ কেজি" and "ডিম: ২ হালি" become "আলু ২ কেজি".
  static String cleanPasted(String text) {
    final out = <String>[];
    for (final raw in text.split(RegExp(r'\r?\n'))) {
      final trimmed = raw.trim();
      // A heading: ends with a colon (or ":-") and has no amount.
      if (RegExp(r'[:：]-?$').hasMatch(trimmed) && !RegExp(r'[0-9০-৯]').hasMatch(trimmed)) continue;
      final line = raw
          // Copied WhatsApp message: "[10:15, 03/12/2026] Name: text"
          .replaceFirst(RegExp(r'^\s*\[[^\]]{1,40}\]\s*[^:\[\]]{1,40}:\s*'), '')
          // Exported WhatsApp chat: "03/12/2026, 10:15 - Name: text"
          .replaceFirst(
              RegExp(r'^\s*[0-9০-৯]{1,4}[/.-][0-9০-৯]{1,2}[/.-][0-9০-৯]{1,4},?\s+[0-9০-৯]{1,2}:[0-9০-৯]{2}(\s?[aApP][mM])?\s+-\s+[^:]{1,40}:\s*'),
              '')
          .replaceAll(RegExp(r'[\u{1F000}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE0F}\u{200D}]', unicode: true), ' ')
          // Bullets and check marks.
          .replaceFirst(RegExp(r'^\s*[-–—•●○◦▪▫■□☐*>·]+\s*'), '')
          // Numbering: "১।", "2)", "(৩)" and "1. " (not "2.5 কেজি").
          .replaceFirst(RegExp(r'^\s*\(?[0-9০-৯]{1,2}\s*[।)]\s*'), '')
          .replaceFirst(RegExp(r'^\s*[0-9০-৯]{1,2}\.\s+'), '')
          // "আলু - ২ কেজি", "চাল = ৫ কেজি", "ডিম: ২ হালি"
          .replaceAll(RegExp(r'\s*[=:]\s+|\s+[-–—=]+\s+'), ' ')
          .trim();
      if (line.isNotEmpty) out.add(line);
    }
    return out.join('\n');
  }

  static Iterable<String> _parts(String input) {
    final joined = input.replaceAllMapped(
      RegExp(r'(^|\s)(আর|এবং|ও|and)(?=\s|$)', caseSensitive: false),
      (m) => '${m[1]},',
    );
    return joined
        // A comma between digits ("১,২০০ গ্রাম") is a thousands separator.
        .split(RegExp(r'(?:(?<![0-9০-৯]),|,(?![0-9০-৯])|[،।;\n])+'))
        .map((part) => part.trim())
        .where((part) => part.isNotEmpty);
  }
}
