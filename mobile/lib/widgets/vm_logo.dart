import 'package:flutter/material.dart';

import '../theme.dart';

/// The VisionMate eye mark from the presentation: a blue gradient eye with a pupil.
class VmLogo extends StatelessWidget {
  VmLogo({super.key, this.size = 120});

  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(width: size, height: size * 0.62, child: CustomPaint(painter: _EyePainter()));
  }
}

class _EyePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final w = s.width, h = s.height;
    final shader = LinearGradient(
      begin: Alignment.topLeft,
      end: Alignment.bottomRight,
      colors: [Color(0xFF5CC8FF), Color(0xFF1E6FFF)],
    ).createShader(Rect.fromLTWH(0, 0, w, h));
    final eye = Path()
      ..moveTo(w * 0.02, h * 0.5)
      ..quadraticBezierTo(w * 0.5, -h * 0.32, w * 0.98, h * 0.5)
      ..quadraticBezierTo(w * 0.5, h * 1.32, w * 0.02, h * 0.5)
      ..close();
    canvas.drawPath(
      eye,
      Paint()
        ..shader = shader
        ..style = PaintingStyle.stroke
        ..strokeWidth = h * 0.2
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(Offset(w / 2, h / 2), h * 0.3, Paint()..shader = shader);
    canvas.drawCircle(Offset(w / 2, h / 2), h * 0.12, Paint()..color = VmColors.bg);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
