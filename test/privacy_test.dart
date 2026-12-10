import 'package:flutter_test/flutter_test.dart';
import 'package:kinbo/core/l10n/app_strings.dart';
import 'package:kinbo/features/profile/data/privacy_repository.dart';

void main() {
  group('wantedListPhoto', () {
    const url = 'https://lh3.googleusercontent.com/a/photo';

    test('shows an https photo when not hidden', () {
      expect(wantedListPhoto(url, hide: false), url);
    });

    test('removes the photo when the person hides it', () {
      expect(wantedListPhoto(url, hide: true), isNull);
    });

    test('never writes a non-https link or a missing photo', () {
      expect(wantedListPhoto('http://example.com/p.png', hide: false), isNull);
      expect(wantedListPhoto(null, hide: false), isNull);
    });
  });

  test('privacy and ad-free strings exist in both languages', () {
    for (final s in const [AppStrings(true), AppStrings(false)]) {
      for (final text in [s.privacy, s.privacyWhoSeesBody, s.showPhotoOnLists, s.clearItemMemory, s.privacyPolicyBody, s.adFree, s.adFreeBody]) {
        expect(text.trim(), isNotEmpty);
      }
    }
    expect(const AppStrings(true).adFree, isNot(const AppStrings(false).adFree));
  });
}
