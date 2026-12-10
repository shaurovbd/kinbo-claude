import 'dart:typed_data';

import 'package:firebase_ai/firebase_ai.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reads a photo of a shopping list (handwritten or printed, Bangla or
/// English) with Gemini through Firebase AI Logic (Gemini Developer API,
/// free on the Spark plan). Returns the items as text, one per line, for
/// QuickParser.cleanPasted; the person checks them before anything is added.
class ListPhotoReader {
  /// Gemini models are retired from time to time. When Firebase lists a
  /// newer Flash model (firebase.google.com/docs/ai-logic/models), change it here.
  static const model = 'gemini-3.8-flash';

  static const _prompt = '''
This photo shows a shopping list, usually handwritten in Bangla, sometimes in English or both.
Write out every item exactly as written, one item per line, with its amount and unit if they are written,
for example: আলু ২ কেজি
Keep the original language and spelling. Do not translate, number, explain or add anything.
Ignore crossed-out items. If there is no shopping list in the photo, reply with nothing.''';

  Future<String> read(Uint8List jpeg) async {
    final gemini = FirebaseAI.googleAI().generativeModel(
      model: model,
      generationConfig: GenerationConfig(temperature: 0),
    );
    final response = await gemini.generateContent([
      Content.multi([TextPart(_prompt), InlineDataPart('image/jpeg', jpeg)]),
    ]).timeout(const Duration(seconds: 60));
    return (response.text ?? '').trim();
  }
}

final listPhotoReaderProvider = Provider<ListPhotoReader>((ref) => ListPhotoReader());
