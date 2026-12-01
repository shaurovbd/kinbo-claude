import 'package:flutter/material.dart';

/// "Continue with Google" in Google's own button colors, with the four-color
/// G. Google's rules: do not recolor or redraw the G, keep the words.
class GoogleButton extends StatelessWidget {
  const GoogleButton({super.key, required this.label, required this.onPressed, this.busy = false});

  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? const Color(0xFFE3E3E3) : const Color(0xFF1F1F1F);
    return OutlinedButton(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(54),
        backgroundColor: dark ? const Color(0xFF131314) : Colors.white,
        foregroundColor: ink,
        side: BorderSide(color: dark ? const Color(0xFF8E918F) : const Color(0xFF747775)),
        shape: const StadiumBorder(),
      ),
      onPressed: busy ? null : onPressed,
      child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        SizedBox.square(
          dimension: 22,
          child: busy
              ? CircularProgressIndicator(strokeWidth: 2, color: ink)
              : const ExcludeSemantics(child: CustomPaint(painter: GoogleGPainter())),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(color: ink, fontSize: 16, fontWeight: FontWeight.w600),
          ),
        ),
      ]),
    );
  }
}

/// Google's G on its 18 x 18 grid.
class GoogleGPainter extends CustomPainter {
  const GoogleGPainter();

  static const _r = Radius.circular(8.997);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / 18, size.height / 18);
    final blue = Path()
      ..moveTo(17.64, 9.2)
      ..relativeCubicTo(0, -0.637, -0.057, -1.251, -0.164, -1.84)
      ..lineTo(9, 7.36)
      ..relativeLineTo(0, 3.481)
      ..relativeLineTo(4.844, 0)
      ..relativeCubicTo(-0.209, 1.125, -0.843, 2.078, -1.796, 2.717)
      ..relativeLineTo(0, 2.258)
      ..relativeLineTo(2.908, 0)
      ..relativeCubicTo(1.702, -1.567, 2.684, -3.874, 2.684, -6.615)
      ..close();
    final green = Path()
      ..moveTo(9, 18)
      ..relativeCubicTo(2.43, 0, 4.467, -0.806, 5.956, -2.18)
      ..relativeLineTo(-2.908, -2.259)
      ..relativeCubicTo(-0.806, 0.54, -1.837, 0.86, -3.048, 0.86)
      ..relativeCubicTo(-2.344, 0, -4.328, -1.584, -5.036, -3.711)
      ..lineTo(0.957, 10.71)
      ..relativeLineTo(0, 2.332)
      ..arcToPoint(const Offset(9, 18), radius: _r, clockwise: false)
      ..close();
    final yellow = Path()
      ..moveTo(3.964, 10.71)
      ..arcToPoint(const Offset(3.682, 9), radius: const Radius.circular(5.41))
      ..relativeCubicTo(0, -0.593, 0.102, -1.17, 0.282, -1.71)
      ..lineTo(3.964, 4.958)
      ..lineTo(0.957, 4.958)
      ..arcToPoint(const Offset(0, 9), radius: _r, clockwise: false)
      ..relativeCubicTo(0, 1.452, 0.348, 2.827, 0.957, 4.042)
      ..relativeLineTo(3.007, -2.332)
      ..close();
    final red = Path()
      ..moveTo(9, 3.58)
      ..relativeCubicTo(1.321, 0, 2.508, 0.454, 3.44, 1.345)
      ..relativeLineTo(2.582, -2.58)
      ..cubicTo(13.463, 0.891, 11.426, 0, 9, 0)
      ..arcToPoint(const Offset(0.957, 4.958), radius: _r, clockwise: false)
      ..lineTo(3.964, 7.29)
      ..cubicTo(4.672, 5.163, 6.656, 3.58, 9, 3.58)
      ..close();
    canvas
      ..drawPath(blue, Paint()..color = const Color(0xFF4285F4))
      ..drawPath(green, Paint()..color = const Color(0xFF34A853))
      ..drawPath(yellow, Paint()..color = const Color(0xFFFBBC05))
      ..drawPath(red, Paint()..color = const Color(0xFFEA4335))
      ..restore();
  }

  @override
  bool shouldRepaint(GoogleGPainter old) => false;
}
