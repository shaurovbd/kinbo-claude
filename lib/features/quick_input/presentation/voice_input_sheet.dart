import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../../../core/constants/catalog.dart';
import '../../../core/l10n/app_strings.dart';
import '../../../core/l10n/locale_controller.dart';
import '../../../core/utils/formatters.dart';
import '../../shopping_lists/domain/models.dart';
import '../../shopping_lists/domain/quick_parser.dart';

/// Listens, shows what it heard and the items it understood, and returns
/// them when the user taps "Add". Several items in one go:
/// "দুই কেজি চাল আর এক হালি ডিম".
Future<List<ProductDraft>?> showVoiceInput(BuildContext context) => showModalBottomSheet<List<ProductDraft>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _VoiceSheet(),
    );

class _VoiceSheet extends ConsumerStatefulWidget {
  const _VoiceSheet();

  @override
  ConsumerState<_VoiceSheet> createState() => _VoiceSheetState();
}

class _VoiceSheetState extends ConsumerState<_VoiceSheet> {
  final _speech = SpeechToText();
  String _heard = '';
  bool _listening = false;
  String? _error;
  String? _localeId;

  @override
  void initState() {
    super.initState();
    _start();
  }

  @override
  void dispose() {
    _speech.cancel();
    super.dispose();
  }

  // Last recognizer status and error code, shown small under the message so a
  // screenshot tells what the phone's speech service did.
  String _diag = '';
  bool _triedDefaultLocale = false;

  void _fail(String message, String code) {
    if (!mounted) return;
    setState(() {
      _listening = false;
      _error = message;
      _diag = code;
    });
  }

  String _messageFor(String code) {
    final s = ref.read(stringsProvider);
    return switch (code) {
      'error_no_match' || 'error_speech_timeout' => s.voiceNothingHeard,
      'error_permission' || 'error_insufficient_permissions' => s.voiceNoPermission,
      'error_network' || 'error_network_timeout' || 'error_server' || 'error_server_disconnected' => s.voiceNetwork,
      'error_language_not_supported' || 'error_language_unavailable' => s.voiceNoLanguage,
      _ => s.voiceError,
    };
  }

  Future<void> _start() async {
    final s = ref.read(stringsProvider);
    setState(() {
      _error = null;
      _heard = '';
      _diag = '';
    });
    bool available;
    try {
      available = await _speech
          .initialize(
            onStatus: (status) {
              if (!mounted) return;
              setState(() {
                _diag = status;
                if (status == 'listening') _listening = true;
                if (status == 'done' || status == 'notListening') _listening = false;
              });
            },
            onError: (SpeechRecognitionError e) {
              if (!mounted) return;
              // A Bangla recognizer the phone does not have: try the phone's own language once.
              final language = e.errorMsg == 'error_language_not_supported' || e.errorMsg == 'error_language_unavailable';
              if (language && _localeId != null && !_triedDefaultLocale) {
                _triedDefaultLocale = true;
                _localeId = null;
                Future.microtask(_start);
                return;
              }
              _fail(_messageFor(e.errorMsg), e.errorMsg);
            },
            // Xiaomi/HyperOS and some other phones do not declare a default
            // recognizer properly; look it up instead. No Bluetooth permission needed.
            options: [SpeechToText.androidIntentLookup, SpeechToText.androidNoBluetooth],
          )
          .timeout(const Duration(seconds: 10));
    } catch (e) {
      _fail(s.voiceUnavailable, e.runtimeType.toString());
      return;
    }
    if (!mounted) return;
    if (!available) {
      _fail(await _speech.hasPermission ? s.voiceUnavailable : s.voiceNoPermission, 'init=false');
      return;
    }
    if (!_triedDefaultLocale) _localeId ??= await _pickLocale();
    try {
      await _speech.listen(
        localeId: _localeId,
        listenFor: const Duration(seconds: 30),
        pauseFor: const Duration(seconds: 4),
        listenOptions: SpeechListenOptions(partialResults: true, listenMode: ListenMode.dictation, cancelOnError: true),
        onResult: (r) {
          if (mounted) setState(() => _heard = r.recognizedWords);
        },
      );
    } catch (e) {
      _fail(s.voiceError, e.runtimeType.toString());
      return;
    }
    if (mounted && _error == null) setState(() => _listening = true);
  }

  /// Bangla recognizer when the app is in Bangla and the phone has one.
  Future<String?> _pickLocale() async {
    final wantBangla = ref.read(settingsProvider).languageCode == 'bn';
    final locales = await _speech.locales();
    for (final l in locales) {
      final id = l.localeId.toLowerCase();
      if (wantBangla ? id.startsWith('bn') : id.startsWith('en')) return l.localeId;
    }
    return null; // phone default
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.s;
    final bnText = ref.watch(settingsProvider).languageCode == 'bn';
    final bn = ref.watch(bnDigitsProvider);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final items = QuickParser.parseMany(_heard);

    return Padding(
      padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Center(
          child: Semantics(
            label: _listening ? s.listening : s.tapToSpeak,
            button: !_listening,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: _listening ? _speech.stop : _start,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                width: _listening ? 96 : 80,
                height: _listening ? 96 : 80,
                decoration: BoxDecoration(color: _listening ? scheme.primaryContainer : scheme.secondaryContainer, shape: BoxShape.circle),
                child: Icon(_listening ? Icons.mic : Icons.mic_none, size: 40, color: scheme.onPrimaryContainer),
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Text(
          _error ?? (_listening ? s.listening : (_heard.isEmpty ? s.tapToSpeak : s.heard)),
          textAlign: TextAlign.center,
          style: theme.textTheme.titleSmall?.copyWith(color: _error != null ? scheme.error : scheme.onSurfaceVariant),
        ),
        if (_error != null) ...[
          const SizedBox(height: 6),
          Text(s.voiceKeyboardTip, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        ],
        if (_diag.isNotEmpty || _localeId != null) ...[
          const SizedBox(height: 4),
          Text('${_localeId ?? 'default'} · $_diag',
              textAlign: TextAlign.center, style: theme.textTheme.labelSmall?.copyWith(color: scheme.outline)),
        ],
        if (_heard.isEmpty && _error == null) ...[
          const SizedBox(height: 6),
          Text(s.voiceExample, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        ],
        if (_heard.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text('"$_heard"', textAlign: TextAlign.center, style: theme.textTheme.bodyLarge),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, alignment: WrapAlignment.center, children: [
            for (final d in items)
              Chip(
                label: Text('${d.name} · ${formatQuantity(d.quantity, bengaliDigits: bn)} ${Catalog.unitLabel(d.unit, bnText)}'),
              ),
          ]),
        ],
        const SizedBox(height: 20),
        FilledButton(
          onPressed: items.isEmpty ? null : () => Navigator.pop(context, items),
          child: Text(s.addItems(formatNumber(items.length, bengaliDigits: bn))),
        ),
      ]),
    );
  }
}
