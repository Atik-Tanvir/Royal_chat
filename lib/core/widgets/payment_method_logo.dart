import 'package:flutter/material.dart';

/// Official brand logo badges for all 10 supported payment and payout methods,
/// backed by bundled PNG assets with crisp vector fallbacks.
class PaymentMethodLogo extends StatelessWidget {
  final String methodName;
  final double size;

  const PaymentMethodLogo({
    super.key,
    required this.methodName,
    this.size = 38,
  });

  static String? _assetPathFor(String m) {
    if (m.contains('bkash')) return 'assets/images/payments/bkash.png';
    if (m.contains('nagad')) return 'assets/images/payments/nagad.png';
    if (m.contains('binance')) return 'assets/images/payments/binance_bep20.png';
    if (m.contains('rocket')) return 'assets/images/payments/rocket.png';
    if (m.contains('epay')) return 'assets/images/payments/epay.png';
    if (m.contains('google')) return 'assets/images/payments/google_pay.png';
    if (m.contains('phonepe')) return 'assets/images/payments/phonepe.png';
    if (m.contains('paytm')) return 'assets/images/payments/paytm.png';
    if (m.contains('pkr') || m.contains('bank')) {
      return 'assets/images/payments/pkr_bank.png';
    }
    if (m.contains('easypaisa')) return 'assets/images/payments/easypaisa.png';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final m = methodName.toLowerCase();
    final assetPath = _assetPathFor(m);

    if (assetPath != null) {
      return Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * 0.13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(size * 0.24),
          border: Border.all(color: const Color(0xFFE2E8F0), width: 1),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.14),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Image.asset(
          assetPath,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.medium,
          errorBuilder: (_, __, ___) => FittedBox(
            fit: BoxFit.contain,
            child: _buildFallback(m),
          ),
        ),
      );
    }

    return _buildFallback(m);
  }

  Widget _buildFallback(String m) {
    if (m.contains('bkash')) {
      return _logoBox(
        bg: const Color(0xFFE2136E),
        child: CustomPaint(
          size: Size(size * 0.64, size * 0.64),
          painter: _BkashBirdPainter(),
        ),
      );
    }
    if (m.contains('nagad')) {
      return _logoBox(
        bg: const Color(0xFFFFFFFF),
        borderColor: const Color(0xFFF26522),
        child: CustomPaint(
          size: Size(size * 0.68, size * 0.68),
          painter: _NagadFlamePainter(),
        ),
      );
    }
    if (m.contains('binance')) {
      return _logoBox(
        bg: const Color(0xFF181A20),
        borderColor: const Color(0xFFF0B90B),
        child: CustomPaint(
          size: Size(size * 0.64, size * 0.64),
          painter: _BinanceDiamondPainter(),
        ),
      );
    }
    if (m.contains('rocket')) {
      return _logoBox(
        bg: const Color(0xFF8C3494),
        child: Stack(
          alignment: Alignment.center,
          children: [
            Transform.rotate(
              angle: -0.65,
              child: Icon(
                Icons.rocket_launch_rounded,
                color: Colors.white,
                size: size * 0.56,
              ),
            ),
          ],
        ),
      );
    }
    if (m.contains('epay')) {
      return _logoBox(
        bg: const Color(0xFF004B9B),
        isCircle: true,
        child: Center(
          child: Transform.rotate(
            angle: -0.1,
            child: RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: 'e',
                    style: TextStyle(
                      color: const Color(0xFF38BDF8),
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      fontSize: size * 0.36,
                    ),
                  ),
                  TextSpan(
                    text: 'pay',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      fontSize: size * 0.30,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }
    if (m.contains('google')) {
      return _logoBox(
        bg: Colors.white,
        borderColor: const Color(0xFFE2E8F0),
        child: CustomPaint(
          size: Size(size * 0.58, size * 0.58),
          painter: _GoogleGPainter(),
        ),
      );
    }
    if (m.contains('phonepe')) {
      return _logoBox(
        bg: const Color(0xFF5F259F),
        isCircle: true,
        child: Center(
          child: Text(
            'पे',
            style: TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w900,
              fontSize: size * 0.50,
              height: 1.05,
            ),
          ),
        ),
      );
    }
    if (m.contains('paytm')) {
      return _logoBox(
        bg: Colors.white,
        borderColor: const Color(0xFF00BAF2),
        child: Center(
          child: RichText(
            text: TextSpan(
              children: [
                TextSpan(
                  text: 'Pay',
                  style: TextStyle(
                    color: const Color(0xFF002970),
                    fontWeight: FontWeight.w900,
                    fontSize: size * 0.25,
                    letterSpacing: -0.4,
                  ),
                ),
                TextSpan(
                  text: 'tm',
                  style: TextStyle(
                    color: const Color(0xFF00BAF2),
                    fontWeight: FontWeight.w900,
                    fontSize: size * 0.25,
                    letterSpacing: -0.4,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (m.contains('pkr') || m.contains('bank')) {
      return _logoBox(
        bg: const Color(0xFF01411C),
        borderColor: const Color(0xFF22C55E),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.account_balance_rounded,
              color: Colors.white,
              size: size * 0.42,
            ),
            Text(
              'PKR',
              style: TextStyle(
                color: const Color(0xFF86EFAC),
                fontSize: size * 0.19,
                fontWeight: FontWeight.w900,
                height: 1.0,
              ),
            ),
          ],
        ),
      );
    }
    if (m.contains('easypaisa')) {
      return _logoBox(
        bg: const Color(0xFF00A859),
        isCircle: true,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                'e',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  fontSize: size * 0.48,
                  height: 0.9,
                ),
              ),
              Text(
                'p',
                style: TextStyle(
                  color: const Color(0xFFD9F99D),
                  fontWeight: FontWeight.w900,
                  fontStyle: FontStyle.italic,
                  fontSize: size * 0.36,
                  height: 0.9,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return _logoBox(
      bg: const Color(0xFF1E293B),
      child: Icon(Icons.payment_rounded, color: Colors.white, size: size * 0.55),
    );
  }

  Widget _logoBox({
    required Color bg,
    required Widget child,
    Color? borderColor,
    bool isCircle = false,
  }) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: bg,
        shape: isCircle ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isCircle ? null : BorderRadius.circular(size * 0.24),
        border: borderColor != null
            ? Border.all(color: borderColor, width: 1.4)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Center(child: child),
    );
  }
}

class _BkashBirdPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final white = Paint()..color = Colors.white;
    final softPink = Paint()..color = const Color(0xFFFFD1E6);

    final mainWing = Path()
      ..moveTo(w * 0.14, h * 0.18)
      ..lineTo(w * 0.62, h * 0.48)
      ..lineTo(w * 0.34, h * 0.88)
      ..close();
    canvas.drawPath(mainWing, white);

    final beak = Path()
      ..moveTo(w * 0.52, h * 0.22)
      ..lineTo(w * 0.88, h * 0.42)
      ..lineTo(w * 0.58, h * 0.52)
      ..close();
    canvas.drawPath(beak, softPink);

    final tail = Path()
      ..moveTo(w * 0.58, h * 0.50)
      ..lineTo(w * 0.82, h * 0.82)
      ..lineTo(w * 0.44, h * 0.66)
      ..close();
    canvas.drawPath(tail, white);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _NagadFlamePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final red = Paint()..color = const Color(0xFFED1C24);
    final orange = Paint()..color = const Color(0xFFF7941D);

    canvas.drawCircle(Offset(w * 0.5, h * 0.56), w * 0.28, orange);
    final flame1 = Path()
      ..moveTo(w * 0.50, h * 0.08)
      ..quadraticBezierTo(w * 0.72, h * 0.32, w * 0.58, h * 0.54)
      ..quadraticBezierTo(w * 0.42, h * 0.34, w * 0.50, h * 0.08);
    canvas.drawPath(flame1, red);

    final flame2 = Path()
      ..moveTo(w * 0.20, h * 0.26)
      ..quadraticBezierTo(w * 0.48, h * 0.38, w * 0.46, h * 0.56)
      ..quadraticBezierTo(w * 0.24, h * 0.48, w * 0.20, h * 0.26);
    canvas.drawPath(flame2, red);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _BinanceDiamondPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final gold = Paint()..color = const Color(0xFFF0B90B);

    void drawDiamond(double cx, double cy, double r) {
      final p = Path()
        ..moveTo(cx, cy - r)
        ..lineTo(cx + r, cy)
        ..lineTo(cx, cy + r)
        ..lineTo(cx - r, cy)
        ..close();
      canvas.drawPath(p, gold);
    }

    drawDiamond(w * 0.50, h * 0.50, w * 0.14);
    drawDiamond(w * 0.50, h * 0.20, w * 0.13);
    drawDiamond(w * 0.50, h * 0.80, w * 0.13);
    drawDiamond(w * 0.20, h * 0.50, w * 0.12);
    drawDiamond(w * 0.80, h * 0.50, w * 0.12);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _GoogleGPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final r = w * 0.44;
    final stroke = w * 0.20;

    final p = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    final rect = Rect.fromCircle(center: center, radius: r);
    p.color = const Color(0xFFEA4335);
    canvas.drawArc(rect, -2.5, 1.8, false, p);
    p.color = const Color(0xFFFBBC05);
    canvas.drawArc(rect, 2.3, 1.5, false, p);
    p.color = const Color(0xFF34A853);
    canvas.drawArc(rect, 0.7, 1.6, false, p);
    p.color = const Color(0xFF4285F4);
    canvas.drawArc(rect, -0.05, 0.85, false, p);

    canvas.drawLine(
      Offset(center.dx, center.dy),
      Offset(center.dx + r + stroke * 0.45, center.dy),
      Paint()
        ..color = const Color(0xFF4285F4)
        ..strokeWidth = stroke,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
