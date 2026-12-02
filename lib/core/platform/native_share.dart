import 'package:flutter/services.dart';

/// Shares text through Android itself (see MainActivity in
/// tool/configure_android.py), so no share plugin is needed.
abstract final class NativeShare {
  static const _channel = MethodChannel('kinbo/share');

  static const whatsApp = ['com.whatsapp', 'com.whatsapp.w4b'];
  static const messenger = ['com.facebook.orca', 'com.facebook.mlite'];

  /// The system share sheet: WhatsApp, Messenger, imo, SMS, email…
  /// False when it could not open (then the text is copied instead).
  static Future<bool> share(String text, {String? title}) async {
    try {
      if (await _channel.invokeMethod<bool>('share', {'text': text, 'title': title}) == true) return true;
    } on MissingPluginException {
      // Tests and platforms without the channel.
    } on PlatformException {
      // Fall through to copying.
    }
    await Clipboard.setData(ClipboardData(text: text));
    return false;
  }

  /// Straight to the first installed app of [packages]; false when none is.
  static Future<bool> shareTo(List<String> packages, String text) async {
    for (final p in packages) {
      try {
        if (await _channel.invokeMethod<bool>('shareTo', {'text': text, 'package': p}) == true) return true;
      } on MissingPluginException {
        return false;
      } on PlatformException {
        continue;
      }
    }
    return false;
  }
}
