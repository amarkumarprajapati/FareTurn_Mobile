import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Custom geometric FareTurn vector emblem (rotating turn arcs + bus front).
class BusConnectLogo extends StatelessWidget {
  const BusConnectLogo({super.key, this.size = 84});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.28),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFFFE066),
              Color(0xFFF5B700),
              Color(0xFFD99500),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFF5B700).withValues(alpha: 0.3),
              blurRadius: size * 0.32,
              offset: Offset(0, size * 0.1),
            ),
            BoxShadow(
              color: const Color(0xFFF5B700).withValues(alpha: 0.12),
              blurRadius: size * 0.85,
              spreadRadius: size * 0.18,
            ),
          ],
        ),
        child: CustomPaint(
          painter: _FareTurnMarkPainter(),
        ),
      ),
    );
  }
}

class _FareTurnMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 64.0;
    const ink = Color(0xFF0A0F1A);

    final arcPaint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.4 * s
      ..strokeCap = StrokeCap.round;

    final rect = Rect.fromCircle(
      center: Offset(32 * s, 32 * s),
      radius: 17.5 * s,
    );

    // Top-left sweeping turn arc
    canvas.drawArc(rect, math.pi * 0.82, math.pi * 0.86, false, arcPaint);
    // Bottom-right sweeping return arc
    canvas.drawArc(rect, -math.pi * 0.16, math.pi * 0.82, false, arcPaint);

    // Arrowhead on top arc
    final arrow = Path()
      ..moveTo(35.5 * s, 11.2 * s)
      ..lineTo(42.2 * s, 17.0 * s)
      ..lineTo(35.8 * s, 21.6 * s);
    final arrowPaint = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.8 * s
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(arrow, arrowPaint);

    // Stylized bus front inside the turn loop
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(23 * s, 25.5 * s, 18 * s, 14 * s),
      Radius.circular(4 * s),
    );
    canvas.drawRRect(body, Paint()..color = ink);

    final windshield = RRect.fromRectAndRadius(
      Rect.fromLTWH(26 * s, 28.5 * s, 12 * s, 5 * s),
      Radius.circular(1.5 * s),
    );
    canvas.drawRRect(windshield, Paint()..color = const Color(0xFFFFD042));

    final lampPaint = Paint()..color = const Color(0xFFF8FAFC);
    canvas.drawCircle(Offset(27.5 * s, 36.2 * s), 1.4 * s, lampPaint);
    canvas.drawCircle(Offset(36.5 * s, 36.2 * s), 1.4 * s, lampPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
