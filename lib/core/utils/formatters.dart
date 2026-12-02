import 'package:intl/intl.dart';

const _bnDigits = ['০', '১', '২', '৩', '৪', '৫', '৬', '৭', '৮', '৯'];

/// Converts ASCII digits to Bengali digits ("123" → "১২৩").
String toBnDigits(String input) =>
    input.replaceAllMapped(RegExp(r'[0-9]'), (m) => _bnDigits[int.parse(m[0]!)]);

/// Converts Bengali digits to ASCII digits ("১২৩" → "123"). Used when parsing
/// what the user typed, which may mix both scripts.
String toAsciiDigits(String input) {
  final buffer = StringBuffer();
  for (final rune in input.runes) {
    final ch = String.fromCharCode(rune);
    final i = _bnDigits.indexOf(ch);
    buffer.write(i >= 0 ? '$i' : ch);
  }
  return buffer.toString();
}

/// Groups a number the Bangladeshi way (1,23,456) and optionally in Bengali
/// digits.
String formatNumber(num value, {required bool bengaliDigits, int decimals = 0}) {
  final negative = value < 0;
  final fixed = value.abs().toStringAsFixed(decimals);
  final parts = fixed.split('.');
  var intPart = parts[0];
  String grouped;
  if (intPart.length <= 3) {
    grouped = intPart;
  } else {
    final last3 = intPart.substring(intPart.length - 3);
    intPart = intPart.substring(0, intPart.length - 3);
    final pairs = <String>[];
    while (intPart.length > 2) {
      pairs.insert(0, intPart.substring(intPart.length - 2));
      intPart = intPart.substring(0, intPart.length - 2);
    }
    if (intPart.isNotEmpty) pairs.insert(0, intPart);
    grouped = '${pairs.join(',')},$last3';
  }
  var out = parts.length > 1 && decimals > 0 ? '$grouped.${parts[1]}' : grouped;
  if (negative) out = '-$out';
  return bengaliDigits ? toBnDigits(out) : out;
}

/// "৳১,২৩৪" — taka with Bangladeshi grouping.
String formatTaka(num value, {required bool bengaliDigits}) =>
    '৳${formatNumber(value, bengaliDigits: bengaliDigits)}';

/// Quantity without useless decimals: 2 → "২", 0.5 → "০.৫".
String formatQuantity(num value, {required bool bengaliDigits}) {
  final text = value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toStringAsFixed(2).replaceFirst(RegExp(r'0+$'), '');
  return bengaliDigits ? toBnDigits(text) : text;
}

/// Month key used by monthlyStats and expenses documents, e.g. "2026-11".
String monthKey(DateTime date) => DateFormat('yyyy-MM').format(date);

/// Parses a price or quantity typed in either script. Returns null if empty
/// or not a number.
num? parseNumber(String raw) {
  final cleaned = toAsciiDigits(raw).replaceAll(',', '').replaceAll('৳', '').trim();
  if (cleaned.isEmpty) return null;
  return num.tryParse(cleaned);
}

/// One spelling for Bangla letters that Unicode allows two ways: য়, ড়, ঢ়
/// as single code points (U+09DF, U+09DC, U+09DD) or as letter + nukta. Phone
/// keyboards and speech engines differ, so names are compared after this.
/// The decomposed form is what Unicode NFC uses.
String normalizeBangla(String input) => input
    .replaceAll('\u09DF', '\u09AF\u09BC')
    .replaceAll('\u09DC', '\u09A1\u09BC')
    .replaceAll('\u09DD', '\u09A2\u09BC');

/// "Hasan Zakaria" → "Hasan", "Md. Rahim Uddin" → "Rahim": the name people
/// call someone by. Common title words in front are skipped.
String firstName(String fullName) {
  final words = fullName.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();
  if (words.isEmpty) return '';
  for (final w in words) {
    if (!_titleWords.contains(w.toLowerCase().replaceAll('.', '').replaceAll('ঃ', ''))) return w;
  }
  return words.first;
}

const _titleWords = {
  'md', 'mohammad', 'mohammed', 'muhammad', 'mohd', 'mr', 'mrs', 'ms', 'dr', 'sk', 'sheikh',
  'মো', 'মোহাম্মদ', 'মুহাম্মদ', 'মোছা', 'ডা', 'শেখ',
};
