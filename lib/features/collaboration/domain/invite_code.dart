/// Invite codes: 8 characters without look-alikes (no I, L, O, 0, 1).
abstract final class InviteCode {
  static const alphabet = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
  static const _c = '[A-HJKMNP-Z2-9]';

  /// Kinbo's web address (Firebase Hosting). Its /j/ links open the app's
  /// join screen; without the app they show a small page with the code.
  static const webHost = 'kinbo-1ac5d.web.app';

  /// The invite link, also what the QR code holds (a phone camera opens it).
  static String link(String code) => 'https://$webHost/j/$code';

  /// "AB12CD34" → "AB12 CD34", easier to read out.
  static String spaced(String code) => code.length == 8 ? '${code.substring(0, 4)} ${code.substring(4)}' : code;

  /// The code inside whatever was pasted or scanned: the code alone (any
  /// case, spaces or dashes), a Kinbo link, or a whole invite message.
  static String? find(String text) {
    final bare = text.toUpperCase().replaceAll(RegExp(r'[\s\-]'), '');
    if (RegExp('^$_c{8}\$').hasMatch(bare)) return bare;
    final link = RegExp('(?:kinbo://join/|/j/)($_c{8})(?![A-Za-z0-9])', caseSensitive: false).firstMatch(text);
    if (link != null) return link.group(1)!.toUpperCase();
    // In a message the code is written in capitals, "AB12 CD34".
    final inText = RegExp('(?<![A-Za-z0-9])($_c{4})[ \-]?($_c{4})(?![A-Za-z0-9])').firstMatch(text);
    if (inText != null) return '${inText.group(1)}${inText.group(2)}';
    return null;
  }
}
