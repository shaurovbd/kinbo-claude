import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/app_strings.dart';
import '../../../core/theme/app_theme.dart';
import 'splash_painters.dart';

/// Kinbo's animated splash. The first frame repeats the native Android splash
/// (bag in the middle of [SplashColors.native]), so the hand-over is invisible;
/// then the scene builds up around the bag.
///
/// Sizes are in "design units": the artwork is 852 units wide.
class SplashScreen extends StatefulWidget {
  const SplashScreen({
    super.key,
    required this.strings,
    required this.onIntroDone,
    this.failed = false,
    this.onRetry,
    this.onReadyToPaint,
    this.minVisible = const Duration(milliseconds: 2500),
  });

  final AppStrings strings;
  final bool failed;
  final VoidCallback onIntroDone;
  final VoidCallback? onRetry;
  final VoidCallback? onReadyToPaint;

  /// How long the splash stays at least, so people can take it in. The intro
  /// animation is part of this time.
  final Duration minVisible;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

const _sky = AssetImage('assets/splash/sky.webp');
const _bag = AssetImage('assets/splash/bag.webp');
const _scene = AssetImage('assets/splash/scene.webp');
const _wordmark = AssetImage('assets/splash/wordmark.webp');

class _SplashScreenState extends State<SplashScreen> with TickerProviderStateMixin {
  late final AnimationController _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600));
  late final AnimationController _idle = AnimationController(vsync: this, duration: const Duration(seconds: 4));
  late final AnimationController _spin = AnimationController(vsync: this, duration: const Duration(milliseconds: 1100));
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _run(reduceMotion: MediaQuery.disableAnimationsOf(context));
  }

  Future<void> _run({required bool reduceMotion}) async {
    // Never wait long for artwork: starting late is worse than popping in.
    await Future.any<void>([
      Future.wait<void>([
        for (final image in const [_sky, _bag, _scene, _wordmark]) precacheImage(image, context, onError: (_, __) {}),
      ]),
      Future<void>.delayed(const Duration(milliseconds: 600)),
    ]);
    widget.onReadyToPaint?.call();
    if (!mounted) return;
    final hold = Future<void>.delayed(widget.minVisible);
    _spin.repeat();
    if (reduceMotion) {
      _intro.value = 1;
    } else {
      _idle.repeat();
      try {
        await _intro.forward().orCancel;
      } on TickerCanceled {
        return;
      }
    }
    await hold;
    if (mounted) widget.onIntroDone();
  }

  @override
  void dispose() {
    _intro.dispose();
    _idle.dispose();
    _spin.dispose();
    super.dispose();
  }

  /// Progress of one part of the intro, between [begin] and [end] (0–1).
  double _at(double begin, double end, [Curve curve = Curves.easeOutCubic]) =>
      Interval(begin, end, curve: curve).transform(_intro.value);

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: SplashColors.sheetBottom,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Theme(
          data: AppTheme.light(),
          child: Material(
            color: SplashColors.native,
            child: MediaQuery.withClampedTextScaling(
              maxScaleFactor: 1.3,
              child: LayoutBuilder(
                builder: (context, box) => AnimatedBuilder(
                  animation: Listenable.merge([_intro, _idle]),
                  builder: (context, _) => _layout(context, box.biggest),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _layout(BuildContext context, Size size) {
    final s = widget.strings;
    final padding = MediaQuery.viewPaddingOf(context);
    final w = size.width, h = size.height;
    final u = w / 852;
    final showScene = h > w * 1.05;

    // Bottom sheet, then the basket standing on it, then the brand above.
    final sheetHeight = math.max(math.min(301 * u, h * 0.17), 132 + padding.bottom);
    final sheetTop = h - sheetHeight;
    final su = math.min(u, h * 0.30 / 395);
    final sceneTop = showScene ? sheetTop - 395 * su : sheetTop;
    final brandTop = padding.top + 12;
    final brandSpace = math.max(sceneTop + (showScene ? 20 * su : -8) - brandTop, 80.0);
    final k = math.min(u, brandSpace / 860);
    final originX = (w - 852 * k) / 2;
    final originY = brandTop + (brandSpace - 860 * k) * 0.6;

    Rect brand(double x, double y, double width, double height) =>
        Rect.fromLTWH(originX + x * k, originY + (y - 230) * k, width * k, height * k);

    // The bag travels from the native splash position to its own place.
    const nativeBag = 150.0;
    final bagEnd = brand(193, 253, 478, 491);
    final bagStart = Rect.fromCenter(center: Offset(w / 2, h / 2), width: nativeBag * 776 / 798, height: nativeBag);
    final bagRect = Rect.lerp(bagStart, bagEnd, _at(0.02, 0.48, Curves.easeInOutCubic))!;
    final settled = _at(0.6, 1);
    final wave = math.sin(_idle.value * 2 * math.pi);

    final skyIn = _at(0, 0.35, Curves.easeOut);
    final sceneIn = _at(0.3, 0.72);
    final sheetIn = _at(0.1, 0.42);
    final wordIn = _at(0.4, 0.68);
    final tagIn = _at(0.52, 0.78);
    final loaderIn = widget.failed ? 1.0 : _at(0.7, 0.95);
    final wordRect = brand(175, 793, 518, 149);

    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.hardEdge,
      children: [
        Opacity(opacity: skyIn, child: const Image(image: _sky, fit: BoxFit.fill, excludeFromSemantics: true)),
        if (showScene)
          Positioned.fill(
            child: CustomPaint(
              painter: LeavesPainter(opacity: _at(0.5, 0.85), drift: wave, unit: su, sceneTop: sceneTop),
            ),
          ),
        if (showScene)
          Positioned(
            left: (w - 852 * su) / 2,
            top: sceneTop + (1 - sceneIn) * 60,
            width: 852 * su,
            height: 510 * su,
            child: Opacity(
              opacity: sceneIn,
              child: _FadedSides(
                enabled: su < u - 0.001,
                child: const Image(image: _scene, fit: BoxFit.fill, excludeFromSemantics: true),
              ),
            ),
          ),
        Positioned.fill(
          child: CustomPaint(
            painter: SheetPainter(top: sheetTop + (1 - sheetIn) * (sheetHeight + 60), waveScale: su),
          ),
        ),
        Positioned.fill(
          child: CustomPaint(
            painter: BrandAccentsPainter(
              bag: bagEnd,
              word: wordRect,
              unit: k,
              shadow: _at(0.3, 0.6),
              sparks: _at(0.42, 0.62, Curves.easeOutBack),
              wordSparks: _at(0.62, 0.82, Curves.easeOutBack),
              swoosh: _at(0.65, 0.95),
              swooshY: brand(0, 1058, 0, 0).top,
            ),
          ),
        ),
        Positioned.fromRect(
          rect: bagRect.translate(0, -wave * 9 * k * settled),
          child: const Image(image: _bag, fit: BoxFit.fill, filterQuality: FilterQuality.medium, excludeFromSemantics: true),
        ),
        Positioned.fromRect(
          rect: wordRect.translate(0, (1 - wordIn) * 24),
          child: Opacity(
            opacity: wordIn,
            child: const Image(
              image: _wordmark,
              fit: BoxFit.fill,
              filterQuality: FilterQuality.medium,
              semanticLabel: 'Kinbo',
            ),
          ),
        ),
        Positioned.fromRect(
          rect: brand(60, 956, 732, 72).translate(0, (1 - tagIn) * 16),
          child: Opacity(
            opacity: tagIn,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                s.splashTagline,
                maxLines: 1,
                style: TextStyle(
                  fontFamily: AppTheme.fontFamily,
                  fontSize: math.max(42 * k, 11),
                  height: 1.3,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
        Positioned(
          left: 24,
          right: 24,
          top: sheetTop + 22,
          bottom: padding.bottom + 8,
          child: Opacity(
            opacity: loaderIn,
            child: Center(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: widget.failed ? _Failure(strings: s, onRetry: widget.onRetry) : _Loading(strings: s, spin: _spin),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

const _sheetText = TextStyle(
  fontFamily: AppTheme.fontFamily,
  fontSize: 14,
  fontWeight: FontWeight.w500,
  color: SplashColors.sheetText,
);

class _Loading extends StatelessWidget {
  const _Loading({required this.strings, required this.spin});

  final AppStrings strings;
  final Animation<double> spin;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        RotationTransition(
          turns: spin,
          child: const CustomPaint(size: Size.square(32), painter: RingPainter()),
        ),
        const SizedBox(height: 12),
        Text(strings.splashLoading, style: _sheetText),
      ]),
    );
  }
}

class _Failure extends StatelessWidget {
  const _Failure({required this.strings, this.onRetry});

  final AppStrings strings;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text(strings.splashFailed, style: _sheetText),
        const SizedBox(height: 8),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: SplashColors.native,
            foregroundColor: Colors.white,
            minimumSize: const Size(140, 48),
          ),
          onPressed: onRetry,
          child: Text(strings.retry),
        ),
      ]),
    );
  }
}

/// Softens the scene's cut edges where it is narrower than the screen.
class _FadedSides extends StatelessWidget {
  const _FadedSides({required this.enabled, required this.child});

  final bool enabled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    return ShaderMask(
      blendMode: BlendMode.dstIn,
      shaderCallback: (rect) => const LinearGradient(
        colors: [Colors.transparent, Colors.white, Colors.white, Colors.transparent],
        stops: [0, 0.14, 0.86, 1],
      ).createShader(rect),
      child: child,
    );
  }
}
