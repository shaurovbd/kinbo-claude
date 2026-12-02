import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/l10n/locale_controller.dart';
import 'features/splash/data/app_bootstrap.dart';
import 'features/splash/presentation/splash_gate.dart';

void main() {
  // Keep the native splash until the Flutter one has its artwork, so the
  // hand-over shows no empty frame.
  final binding = WidgetsFlutterBinding.ensureInitialized();
  binding.deferFirstFrame();

  runApp(SplashGate(
    bootstrap: bootstrapKinbo,
    language: savedLanguage,
    onReadyToPaint: binding.allowFirstFrame,
    builder: (prefs) => ProviderScope(
      overrides: [sharedPreferencesProvider.overrideWithValue(prefs)],
      child: const KinboApp(),
    ),
  ));
}
