import 'package:flutter/material.dart';

/// Crisp golden 3D royal coin icon with a faceted crown crest (no `$` symbol).
class RoyalCoinIcon extends StatelessWidget {
  final double size;

  const RoyalCoinIcon({super.key, this.size = 18});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFDE047),
            Color(0xFFF59E0B),
            Color(0xFFD97706),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFD97706).withValues(alpha: 0.35),
            blurRadius: size * 0.22,
            offset: Offset(0, size * 0.06),
          ),
        ],
      ),
      child: CustomPaint(
        size: Size.square(size),
        painter: _RoyalCoinPainter(),
      ),
    );
  }
}

class _RoyalCoinPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final radius = w / 2;

    // Outer metallic highlight ring
    final outerRimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.08).clamp(0.8, 2.5)
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFFFEF9C3),
          Color(0xFFD97706),
        ],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius * 0.92, outerRimPaint);

    // Inner recessed coin face with radial golden sheen
    final innerRadius = radius * 0.76;
    final innerFacePaint = Paint()
      ..shader = const RadialGradient(
        center: Alignment(-0.28, -0.32),
        radius: 1.05,
        colors: [
          Color(0xFFFDE047),
          Color(0xFFF59E0B),
          Color(0xFFB45309),
        ],
        stops: [0.0, 0.58, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: innerRadius));
    canvas.drawCircle(center, innerRadius, innerFacePaint);

    // Subtle inner bevel ring
    final innerBevelPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.055).clamp(0.6, 1.8)
      ..color = const Color(0xFF92400E).withValues(alpha: 0.45);
    canvas.drawCircle(center, innerRadius, innerBevelPaint);

    // Embossed 3-point royal crown crest (white / warm-gold, no '$' sign)
    final crownPath = Path()
      ..moveTo(w * 0.26, h * 0.65)
      ..lineTo(w * 0.23, h * 0.40)
      ..lineTo(w * 0.38, h * 0.50)
      ..lineTo(w * 0.50, h * 0.30)
      ..lineTo(w * 0.62, h * 0.50)
      ..lineTo(w * 0.77, h * 0.40)
      ..lineTo(w * 0.74, h * 0.65)
      ..close();

    // Subtle dark-gold shadow underneath for 3D embossed depth
    canvas.save();
    canvas.translate(0, h * 0.035);
    canvas.drawPath(
      crownPath,
      Paint()..color = const Color(0xFF92400E).withValues(alpha: 0.55),
    );
    canvas.restore();

    final crownFill = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFFFFFFFF),
          Color(0xFFFEF08A),
        ],
      ).createShader(Rect.fromLTWH(w * 0.22, h * 0.30, w * 0.56, h * 0.38));
    canvas.drawPath(crownPath, crownFill);

    // Base bar beneath the crown
    final baseRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.28, h * 0.68, w * 0.44, h * 0.075),
      Radius.circular(w * 0.04),
    );
    canvas.drawRRect(
      baseRect,
      Paint()..color = const Color(0xFFFFFBEB),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
