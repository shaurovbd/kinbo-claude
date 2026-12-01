import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Everything that must be ready before the first real screen. Safe to call
/// again after a failure (the splash screen's "try again").
Future<SharedPreferences> bootstrapKinbo() async {
  // On Android, Firebase reads its settings from google-services.json, which
  // CI places into the build from a GitHub secret (never committed).
  if (Firebase.apps.isEmpty) await Firebase.initializeApp();

  // Offline first: keep everything the user has seen, queue writes offline.
  FirebaseFirestore.instance.settings = const Settings(
    persistenceEnabled: true,
    cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
  );

  await initializeDateFormatting();
  return SharedPreferences.getInstance();
}

/// The saved app language ("lang" in SettingsController), read early so the
/// splash speaks it too.
Future<String> savedLanguage() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString('lang') ?? 'bn';
}
