import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show TickerCanceled;
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/l10n/app_strings.dart';
import 'splash_screen.dart';

/// Shows the splash while the app starts, then fades into it. A start that
/// fails or takes too long offers a retry instead of hanging.
class SplashGate extends StatefulWidget {
  const SplashGate({
    super.key,
    required this.bootstrap,
    required this.builder,
    this.language,
    this.onReadyToPaint,
    this.timeout = const Duration(seconds: 15),
  });

  final Future<SharedPreferences> Function() bootstrap;
  final Widget Function(SharedPreferences prefs) builder;

  /// Reads the saved language code. Bangla until it answers.
  final Future<String> Function()? language;

  /// Called once, when the artwork is decoded: the native splash may go.
  final VoidCallback? onReadyToPaint;

  final Duration timeout;

  @override
  State<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends State<SplashGate> with SingleTickerProviderStateMixin {
  late final AnimationController _exit = AnimationController(vsync: this, duration: const Duration(milliseconds: 350));
  late final Animation<double> _opacity = ReverseAnimation(_exit);

  SharedPreferences? _prefs;
  Timer? _timer;
  bool _bangla = true;
  bool _introDone = false;
  bool _failed = false;
  bool _leaving = false;
  bool _gone = false;

  @override
  void initState() {
    super.initState();
    _readLanguage();
    _start();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _exit.dispose();
    super.dispose();
  }

  Future<void> _readLanguage() async {
    try {
      final code = await widget.language?.call();
      if (mounted && code != null) setState(() => _bangla = code == 'bn');
    } catch (_) {
      // Keep Bangla; the bootstrap reports real storage problems.
    }
  }

  Future<void> _start() async {
    _timer?.cancel();
    _timer = Timer(widget.timeout, () {
      if (mounted && _prefs == null) setState(() => _failed = true);
    });
    try {
      final prefs = await widget.bootstrap();
      // A slow first attempt may still finish after its timeout: use it.
      if (!mounted || _prefs != null) return;
      _timer?.cancel();
      setState(() {
        _prefs = prefs;
        _failed = false;
      });
      _leaveWhenReady();
    } catch (e, stack) {
      debugPrint('Kinbo start failed: $e\n$stack');
      if (!mounted || _prefs != null) return;
      _timer?.cancel();
      setState(() => _failed = true);
    }
  }

  void _retry() {
    setState(() => _failed = false);
    _start();
  }

  void _onIntroDone() {
    if (!mounted || _introDone) return;
    setState(() => _introDone = true);
    _leaveWhenReady();
  }

  Future<void> _leaveWhenReady() async {
    if (_prefs == null || !_introDone || _leaving) return;
    _leaving = true;
    // Let the first real screen build behind the splash before fading.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted) return;
    try {
      await _exit.forward().orCancel;
    } on TickerCanceled {
      return;
    }
    if (mounted) setState(() => _gone = true);
  }

  @override
  Widget build(BuildContext context) {
    final prefs = _prefs;
    return Stack(
      fit: StackFit.expand,
      textDirection: TextDirection.ltr,
      children: [
        if (prefs != null && _introDone) KeyedSubtree(key: const ValueKey('app'), child: widget.builder(prefs)),
        if (!_gone)
          IgnorePointer(
            key: const ValueKey('splash'),
            ignoring: _leaving,
            child: FadeTransition(
              opacity: _opacity,
              child: SplashScreen(
                strings: AppStrings(_bangla),
                failed: _failed,
                onRetry: _retry,
                onIntroDone: _onIntroDone,
                onReadyToPaint: widget.onReadyToPaint,
              ),
            ),
          ),
      ],
    );
  }
}
