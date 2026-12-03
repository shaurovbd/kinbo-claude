import '../../../core/utils/formatters.dart';

/// Pictures for common items, in assets/items/{key}.webp.
///
/// A name matches an icon when one of the icon's names appears in it as whole
/// words: "মিনিকেট চাল" and "rice 5kg" show rice, but "চালকুমড়া" does not.
/// The most specific name wins, so "ইলিশ মাছ" is hilsa, not just fish, and
/// "মরিচ গুঁড়া" is chilli powder, not green chilli.
abstract final class ItemIcons {
  static const folder = 'assets/items';

  /// Icon key → names in Bangla, English and Banglish.
  static const names = <String, List<String>>{
    // Vegetables
    'potol': ['পটল', 'pointed gourd', 'potol', 'parwal'],
    'okra': ['ঢেঁড়স', 'ঢেড়স', 'ভেন্ডি', 'okra', 'ladies finger', 'dherosh'],
    'bitter_gourd': ['করলা', 'উচ্ছে', 'bitter gourd', 'korola'],
    'green_banana': ['কাঁচকলা', 'কাঁচা কলা', 'green banana', 'plantain', 'kachkola'],
    'potato': ['আলু', 'potato', 'potatoes', 'alu', 'aloo'],
    'onion': ['পেঁয়াজ', 'পিঁয়াজ', 'পেয়াজ', 'onion', 'onions', 'piyaj', 'peyaj', 'pyaj'],
    'tomato': ['টমেটো', 'tomato', 'tomatoes'],
    'garlic': ['রসুন', 'রশুন', 'garlic', 'roshun', 'rosun'],
    'ginger': ['আদা', 'ginger', 'ada'],
    'green_chilli': ['কাঁচা মরিচ', 'মরিচ', 'green chilli', 'green chillies', 'chilli', 'chillies', 'morich'],
    'coriander_leaves': ['ধনেপাতা', 'ধনে পাতা', 'coriander leaves', 'coriander', 'dhonepata'],
    'spinach': ['পালং শাক', 'পালং', 'শাক', 'spinach', 'leafy greens', 'greens'],
    'red_amaranth': ['লাল শাক', 'লালশাক', 'red amaranth', 'lal shak'],
    'mint': ['পুদিনা', 'পুদিনা পাতা', 'mint', 'pudina'],
    'cabbage': ['বাঁধাকপি', 'বাধাকপি', 'cabbage'],
    'cauliflower': ['ফুলকপি', 'cauliflower'],
    'carrot': ['গাজর', 'carrot', 'carrots', 'gajor'],
    'brinjal': ['বেগুন', 'brinjal', 'aubergine', 'eggplant', 'begun'],
    'beans': ['শিম', 'শীম', 'বরবটি', 'beans', 'bean', 'shim'],
    'pumpkin': ['মিষ্টি কুমড়া', 'কুমড়া', 'pumpkin', 'kumra'],
    'bottle_gourd': ['লাউ', 'bottle gourd', 'lau'],
    'ridge_gourd': ['ঝিঙা', 'ঝিঙ্গা', 'ধুন্দল', 'ridge gourd', 'jhinga'],
    // Fruits
    'banana': ['কলা', 'সাগর কলা', 'banana', 'bananas', 'kola'],
    'apple': ['আপেল', 'apple', 'apples'],
    'orange': ['কমলা', 'মাল্টা', 'orange', 'oranges', 'malta'],
    'grapes': ['আঙ্গুর', 'আঙুর', 'grapes', 'grape'],
    'mango': ['আম', 'mango', 'mangoes'],
    'watermelon': ['তরমুজ', 'watermelon'],
    'dates': ['খেজুর', 'dates', 'date', 'khejur'],
    // Fish and meat
    'hilsa': ['ইলিশ', 'ইলিশ মাছ', 'hilsa', 'ilish'],
    'fish': ['মাছ', 'রুই', 'রুই মাছ', 'কাতলা', 'কাতলা মাছ', 'fish', 'rui', 'rohu', 'katla', 'mach', 'maach'],
    'fish_2': ['পাঙ্গাস', 'পাঙাস', 'তেলাপিয়া', 'pangas', 'pangasius', 'tilapia'],
    'small_fish': ['ছোট মাছ', 'মলা', 'পুঁটি', 'কাচকি', 'টেংরা', 'small fish'],
    'prawn': ['চিংড়ি', 'চিংড়ি মাছ', 'prawn', 'prawns', 'shrimp', 'chingri'],
    'chicken': ['মুরগি', 'মুরগির মাংস', 'মুরগী', 'ব্রয়লার', 'chicken', 'murgi'],
    'beef': ['গরুর মাংস', 'মাংস', 'beef', 'meat', 'gorur mangsho'],
    'mutton': ['খাসির মাংস', 'খাসি', 'mutton', 'goat meat', 'khashi'],
    'eggs': ['ডিম', 'egg', 'eggs', 'dim'],
    // Dairy and drinks
    'milk': ['দুধ', 'গুঁড়া দুধ', 'milk', 'dudh'],
    'yogurt': ['দই', 'টক দই', 'মিষ্টি দই', 'yogurt', 'yoghurt', 'curd', 'doi'],
    'ghee': ['ঘি', 'ghee'],
    'tea': ['চা', 'চা পাতা', 'tea', 'tea leaves', 'cha'],
    'coffee': ['কফি', 'coffee'],
    // Grocery
    'rice': ['চাল', 'মিনিকেট', 'নাজিরশাইল', 'বাসমতি চাল', 'পোলাওর চাল', 'rice', 'basmati rice', 'polao rice', 'chal', 'chaal', 'chawal'],
    'puffed_rice': ['মুড়ি', 'puffed rice', 'muri'],
    'flattened_rice': ['চিড়া', 'চিড়ে', 'flattened rice', 'chira'],
    'semai': ['সেমাই', 'লাচ্ছা সেমাই', 'vermicelli', 'semai', 'shemai'],
    'noodles': ['নুডলস', 'নুডুলস', 'noodles', 'noodle'],
    'biscuits': ['বিস্কুট', 'বিস্কিট', 'biscuits', 'biscuit', 'cookies'],
    'flour': ['আটা', 'ময়দা', 'বেসন', 'সুজি', 'flour', 'atta', 'maida', 'gram flour'],
    'sugar': ['চিনি', 'sugar', 'chini'],
    'sugar_pack': ['চিনি প্যাকেট', 'প্যাকেট চিনি', 'sugar pack'],
    'salt': ['লবণ', 'নুন', 'salt', 'lobon'],
    'red_lentil': ['মসুর ডাল', 'ডাল', 'red lentils', 'lentils', 'lentil', 'dal', 'masoor dal'],
    'mung_dal': ['মুগ ডাল', 'মুগ', 'mung dal', 'moong dal'],
    'chickpeas': ['ছোলা', 'বুট', 'chickpeas', 'chola'],
    'kidney_beans': ['রাজমা', 'kidney beans', 'rajma'],
    'soybean_oil': ['সয়াবিন তেল', 'সয়াবিন', 'তেল', 'soybean oil', 'oil', 'cooking oil'],
    'mustard_oil': ['সরিষার তেল', 'সর্ষের তেল', 'mustard oil'],
    // Spices
    'turmeric': ['হলুদ', 'হলুদ গুঁড়া', 'turmeric', 'turmeric powder', 'holud'],
    'chilli_powder': ['মরিচ গুঁড়া', 'মরিচের গুঁড়া', 'chilli powder', 'chili powder'],
    'paprika': ['শুকনা মরিচ', 'শুকনো মরিচ', 'dried chilli', 'paprika'],
    'cumin_powder': ['জিরা', 'জিরা গুঁড়া', 'cumin', 'cumin powder', 'jira'],
    'coriander_powder': ['ধনে গুঁড়া', 'ধনিয়া গুঁড়া', 'coriander powder'],
    'black_seed': ['কালিজিরা', 'কালোজিরা', 'black seed', 'nigella'],
    'garam_masala': ['গরম মসলা', 'মসলা', 'বিরিয়ানি মসলা', 'garam masala', 'masala', 'spices'],
    // Household and personal care
    'soap': ['সাবান', 'soap', 'saban'],
    'detergent': ['ডিটারজেন্ট', 'গুঁড়া সাবান', 'detergent', 'washing powder'],
    'toothpaste': ['টুথপেস্ট', 'পেস্ট', 'toothpaste'],
    'tissue': ['টিস্যু', 'টিস্যু পেপার', 'tissue', 'tissues', 'tissue paper'],
  };

  /// Chosen as "no picture": the category symbol is shown instead.
  static const none = 'none';

  static bool isKnown(String? key) => key != null && names.containsKey(key);

  /// The picture to show: a chosen one ([iconKey]) first, then the one the
  /// name finds. Null for "no picture" or when nothing fits.
  static String? resolve(String name, {String? iconKey}) {
    if (iconKey == none) return null;
    if (isKnown(iconKey)) return '$folder/$iconKey.webp';
    return assetFor(name);
  }

  /// A short name for the picture itself, for the picker.
  static String label(String key, {required bool bangla}) {
    final all = names[key] ?? const <String>[];
    final english = all.where((n) => RegExp(r'^[a-z ]+$').hasMatch(n));
    if (bangla) return all.isEmpty ? key : all.first;
    return english.isEmpty ? key.replaceAll('_', ' ') : english.first;
  }

  /// Asset path of the picture for [name], or null when none fits.
  static String? assetFor(String name) {
    final key = keyFor(name);
    return key == null ? null : '$folder/$key.webp';
  }

  /// Icon key for [name], or null.
  static String? keyFor(String name) {
    final text = ' ${_clean(name)} ';
    if (text.trim().isEmpty) return null;
    final exact = _byName[text.trim()];
    if (exact != null) return exact;
    // Longest matching name first: the most specific one.
    for (final (alias, key) in _byLength) {
      if (text.contains(' $alias ')) return key;
    }
    return null;
  }

  static String _clean(String s) =>
      normalizeBangla(s.toLowerCase()).replaceAll(RegExp(r'[0-9০-৯.,()\-/]+'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();

  static final _byName = {
    for (final e in names.entries)
      for (final alias in e.value) _clean(alias): e.key,
  };

  static final _byLength = [for (final e in _byName.entries) (e.key, e.value)]
    ..sort((a, b) => b.$1.length.compareTo(a.$1.length));
}
