import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Overridden in main() with the instance loaded before runApp.
final sharedPreferencesProvider = Provider<SharedPreferences>(
  (ref) => throw UnimplementedError('sharedPreferencesProvider must be overridden'),
);

/// Small on-device settings: language, theme and digit style.
class AppSettings {
  const AppSettings({
    required this.languageCode,
    required this.themeMode,
    required this.bengaliDigits,
    this.smartSuggestions = true,
  });

  final String languageCode;
  final ThemeMode themeMode;
  final bool bengaliDigits;

  /// On-device suggestions (Phase 9). Off hides every suggestion.
  final bool smartSuggestions;

  AppSettings copyWith({String? languageCode, ThemeMode? themeMode, bool? bengaliDigits, bool? smartSuggestions}) => AppSettings(
        languageCode: languageCode ?? this.languageCode,
        themeMode: themeMode ?? this.themeMode,
        bengaliDigits: bengaliDigits ?? this.bengaliDigits,
        smartSuggestions: smartSuggestions ?? this.smartSuggestions,
      );
}

class SettingsController extends Notifier<AppSettings> {
  static const _kLang = 'lang';
  static const _kTheme = 'theme';
  static const _kDigits = 'bnDigits';
  static const _kSmart = 'smartSuggestions';

  SharedPreferences get _prefs => ref.read(sharedPreferencesProvider);

  @override
  AppSettings build() {
    final prefs = ref.watch(sharedPreferencesProvider);
    final lang = prefs.getString(_kLang) ?? 'bn';
    return AppSettings(
      languageCode: lang,
      themeMode: ThemeMode.values.byName(prefs.getString(_kTheme) ?? ThemeMode.system.name),
      bengaliDigits: prefs.getBool(_kDigits) ?? (lang == 'bn'),
      smartSuggestions: prefs.getBool(_kSmart) ?? true,
    );
  }

  Future<void> setLanguage(String code) async {
    await _prefs.setString(_kLang, code);
    await _prefs.setBool(_kDigits, code == 'bn');
    state = state.copyWith(languageCode: code, bengaliDigits: code == 'bn');
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    await _prefs.setString(_kTheme, mode.name);
    state = state.copyWith(themeMode: mode);
  }

  Future<void> setSmartSuggestions(bool value) async {
    await _prefs.setBool(_kSmart, value);
    state = state.copyWith(smartSuggestions: value);
  }

  Future<void> setBengaliDigits(bool value) async {
    await _prefs.setBool(_kDigits, value);
    state = state.copyWith(bengaliDigits: value);
  }
}

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(SettingsController.new);

final localeProvider = Provider<Locale>((ref) => Locale(ref.watch(settingsProvider).languageCode));

/// Whether numbers should be shown in Bengali digits.
final bnDigitsProvider = Provider<bool>((ref) => ref.watch(settingsProvider).bengaliDigits);
