// Implements: UI-001, GEN-001
import 'package:flutter/material.dart';

/// The CR Dairy Farms mark: a milk drop with "CR" and a small ripple, drawn in code so it needs no image file.
// @req UI-001, GEN-001
class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.size = 120, this.onDark = true});

  final double size;

  /// True on the green brand colour (white drop); false on a light surface (green drop).
  final bool onDark;

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: size, height: size, child: CustomPaint(painter: _LogoPainter(onDark: onDark)));
  }
}

// @req UI-001
class _LogoPainter extends CustomPainter {
  _LogoPainter({required this.onDark});

  final bool onDark;
  static const Color _green = Color(0xFF1B6E3C);

  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width;
    final drop = Path()
      ..moveTo(w * 0.5, w * 0.04)
      ..cubicTo(w * 0.5, w * 0.04, w * 0.14, w * 0.42, w * 0.14, w * 0.62)
      ..cubicTo(w * 0.14, w * 0.82, w * 0.30, w * 0.92, w * 0.5, w * 0.92)
      ..cubicTo(w * 0.70, w * 0.92, w * 0.86, w * 0.82, w * 0.86, w * 0.62)
      ..cubicTo(w * 0.86, w * 0.42, w * 0.5, w * 0.04, w * 0.5, w * 0.04)
      ..close();
    final fill = onDark ? Colors.white : _green;
    final ink = onDark ? _green : Colors.white;
    canvas.drawPath(drop, Paint()..color = fill);
    // Soft highlight on the left of the drop.
    canvas.drawPath(
      Path()
        ..moveTo(w * 0.30, w * 0.60)
        ..quadraticBezierTo(w * 0.30, w * 0.46, w * 0.40, w * 0.36),
      Paint()
        ..color = ink.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = w * 0.035
        ..strokeCap = StrokeCap.round,
    );
    final tp = TextPainter(
      text: TextSpan(text: 'CR', style: TextStyle(color: ink, fontSize: w * 0.30, fontWeight: FontWeight.w900, letterSpacing: w * 0.01)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset((w - tp.width) / 2, w * 0.62 - tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant _LogoPainter old) => old.onDark != onDark;
}
