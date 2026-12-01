import 'dart:math' as math;

import 'package:flutter/material.dart';

abstract final class SplashColors {
  /// Also in tool/android_res/values/kinbo_colors.xml: keep them the same.
  static const native = Color(0xFF0048EC);
  static const sheetTop = Color(0xFFFBFAFF);
  static const sheetBottom = Color(0xFFE1EEFE);
  static const sheetText = Color(0xFF3E4A7A);
  static const teal = Color(0xFF00DDB4);
  static const sky = Color(0xFF0AA5E8);
  static const spark = Color(0xFFFFC72E);
  static const sparkEnd = Color(0xFFFF8A3D);
}

/// The white wave at the bottom with its teal rim. [waveScale] is in pixels
/// per design unit for the height of the wave; it always spans the full width.
class SheetPainter extends CustomPainter {
  const SheetPainter({required this.top, required this.waveScale});

  final double top;
  final double waveScale;

  Path _wave(Size size, double lift) {
    final x = size.width / 852;
    double y(double design) => top + (design - 1545 - lift) * waveScale;
    return Path()
      ..moveTo(0, y(1645))
      ..cubicTo(115 * x, y(1575), 245 * x, y(1549), 375 * x, y(1549))
      ..cubicTo(540 * x, y(1549), 640 * x, y(1588), 725 * x, y(1608))
      ..cubicTo(770 * x, y(1618), 815 * x, y(1621), 852 * x, y(1618))
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (top >= size.height) return;
    final bounds = Rect.fromLTRB(0, top, size.width, size.height);
    canvas.drawPath(
      _wave(size, 13),
      Paint()..shader = const LinearGradient(colors: [SplashColors.teal, SplashColors.sky]).createShader(bounds),
    );
    canvas.drawPath(
      _wave(size, 0),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [SplashColors.sheetTop, SplashColors.sheetBottom],
        ).createShader(bounds),
    );
  }

  @override
  bool shouldRepaint(SheetPainter old) => old.top != top || old.waveScale != waveScale;
}

/// Bag shadow, yellow sparks and the orange line under the tagline.
class BrandAccentsPainter extends CustomPainter {
  const BrandAccentsPainter({
    required this.bag,
    required this.word,
    required this.unit,
    required this.shadow,
    required this.sparks,
    required this.wordSparks,
    required this.swoosh,
    required this.swooshY,
  });

  final Rect bag;
  final Rect word;
  final double unit;
  final double shadow;
  final double sparks;
  final double wordSparks;
  final double swoosh;
  final double swooshY;

  void _spark(Canvas canvas, Offset center, double degrees, double grow) {
    if (grow <= 0) return;
    // A drop: thin towards the bag, round at the far end.
    final path = Path()
      ..moveTo(-28, 0)
      ..cubicTo(-30, -9, 8, -16, 18, -13)
      ..cubicTo(34, -9, 34, 9, 18, 13)
      ..cubicTo(8, 16, -30, 9, -28, 0)
      ..close();
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(degrees * math.pi / 180)
      ..scale(grow * unit)
      ..drawPath(path, Paint()..color = SplashColors.spark)
      ..restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (shadow > 0) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(bag.center.dx, bag.bottom - 6 * unit),
          width: bag.width * 0.95,
          height: 44 * unit,
        ),
        Paint()
          ..color = const Color(0xFF001A8C).withValues(alpha: 0.55 * shadow)
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, math.max(20 * unit, 1)),
      );
    }
    Offset fromBag(double x, double y) => bag.topLeft + Offset(x - 193, y - 253) * unit;
    _spark(canvas, fromBag(656, 315), -63, sparks);
    _spark(canvas, fromBag(682, 349), -32, sparks);
    Offset fromWord(double x, double y) => word.topLeft + Offset(x - 175, y - 793) * unit;
    _spark(canvas, fromWord(699, 798), -55, wordSparks * 0.85);
    _spark(canvas, fromWord(727, 820), -30, wordSparks * 0.85);

    if (swoosh > 0) {
      final mid = word.center.dx;
      final left = mid - 160 * unit, right = mid + 160 * unit;
      final path = Path()
        ..moveTo(left, swooshY + 21 * unit)
        ..quadraticBezierTo(mid, swooshY - 62 * unit, right, swooshY + 5 * unit)
        ..quadraticBezierTo(mid, swooshY - 44 * unit, left, swooshY + 21 * unit)
        ..close();
      final bounds = Rect.fromLTRB(left, swooshY - 60 * unit, right, swooshY + 40 * unit);
      canvas
        ..save()
        ..clipRect(Rect.fromLTRB(left, bounds.top, left + bounds.width * swoosh, bounds.bottom))
        ..drawPath(
          path,
          Paint()..shader = const LinearGradient(colors: [SplashColors.spark, SplashColors.sparkEnd]).createShader(bounds),
        )
        ..restore();
    }
  }

  @override
  bool shouldRepaint(BrandAccentsPainter old) =>
      old.bag != bag ||
      old.word != word ||
      old.unit != unit ||
      old.swooshY != swooshY ||
      old.shadow != shadow ||
      old.sparks != sparks ||
      old.wordSparks != wordSparks ||
      old.swoosh != swoosh;
}

/// Two leaves that drift slowly beside the basket.
class LeavesPainter extends CustomPainter {
  const LeavesPainter({required this.opacity, required this.drift, required this.unit, required this.sceneTop});

  final double opacity;
  final double drift;
  final double unit;
  final double sceneTop;

  void _leaf(Canvas canvas, Offset center, double length, double degrees) {
    final l = length / 2;
    final path = Path()
      ..moveTo(-l, 0)
      ..cubicTo(-l * 0.5, -l * 0.75, l * 0.5, -l * 0.6, l, 0)
      ..cubicTo(l * 0.4, l * 0.65, -l * 0.5, l * 0.55, -l, 0)
      ..close();
    final fill = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          const Color(0xFF9BE22D).withValues(alpha: opacity),
          const Color(0xFF1F9A32).withValues(alpha: opacity),
        ],
      ).createShader(Rect.fromLTRB(-l, -l * 0.6, l, l * 0.6));
    final vein = Paint()
      ..color = const Color(0xFF178A2C).withValues(alpha: 0.5 * opacity)
      ..strokeWidth = math.max(2.5 * unit, 0.8);
    canvas
      ..save()
      ..translate(center.dx, center.dy)
      ..rotate(degrees * math.pi / 180)
      ..drawPath(path, fill)
      ..drawLine(Offset(-l * 0.85, 0), Offset(l * 0.8, 0), vein)
      ..restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (opacity <= 0) return;
    final y = sceneTop - 1150 * unit;
    _leaf(canvas, Offset(71 * unit, y + (1158 + drift * 12) * unit), 92 * unit, 34 + drift * 7);
    _leaf(canvas, Offset(size.width - 75 * unit, y + (1077 - drift * 14) * unit), 148 * unit, -38 - drift * 6);
  }

  @override
  bool shouldRepaint(LeavesPainter old) =>
      old.opacity != opacity || old.drift != drift || old.unit != unit || old.sceneTop != sceneTop;
}

/// The loading ring; the caller rotates it.
class RingPainter extends CustomPainter {
  const RingPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(2.5);
    Paint stroke() => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, stroke()..color = const Color(0xFFD9EBFA));
    canvas.drawArc(
      rect,
      0.2,
      math.pi * 1.45,
      false,
      stroke()
        ..shader = const SweepGradient(colors: [SplashColors.teal, SplashColors.sky, SplashColors.teal]).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(RingPainter old) => false;
}
