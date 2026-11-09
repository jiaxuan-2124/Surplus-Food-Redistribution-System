import 'package:flutter/material.dart';

/// Custom vector icons matching the SecondPlate Figma bottom navigation bars.
/// Each icon renders in [color] so it automatically turns green (#1B5E37) when active
/// and grey when inactive.
class SecondPlateNavIcons {
  static const Color activeGreen = Color(0xFF1B5E37);
  static const Color inactiveGrey = Color(0xFF757575);

  // ---------------------------------------------------------------------------
  // CUSTOMER ICONS
  // ---------------------------------------------------------------------------

  /// 1. Explore: Circle with tilted diamond compass needle and center dot
  static Widget explore({required Color color, double size = 26}) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ExploreCompassPainter(color),
    );
  }

  /// 2. My Passes: Ticket outline with side notches and vertical dashed line
  static Widget ticket({required Color color, double size = 26}) {
    return CustomPaint(
      size: Size.square(size),
      painter: _TicketPassPainter(color),
    );
  }

  /// 3. Impact: 4 outlined vertical bars (short, medium-tall, medium, tall)
  static Widget impact({required Color color, double size = 26}) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ImpactBarsPainter(color),
    );
  }

  /// 4. Profile: Outlined head circle and open shoulder arch
  static Widget profile({required Color color, double size = 26}) {
    return CustomPaint(
      size: Size.square(size),
      painter: _ProfileUserPainter(color),
    );
  }

  // ---------------------------------------------------------------------------
  // MERCHANT ICONS
  // ---------------------------------------------------------------------------

  /// 1. Surplus: Isometric 3D package box with bottom-right checkmark
  static Widget surplusBox({required Color color, double size = 26}) {
    return CustomPaint(
      size: Size.square(size),
      painter: _SurplusBoxPainter(color),
    );
  }

  /// 2. QR Scan: Four corner brackets with horizontal scan line in center
  static Widget qrScanner({required Color color, double size = 26}) {
    return CustomPaint(
      size: Size.square(size),
      painter: _QrScannerPainter(color),
    );
  }

  /// 3. Insights: Upward trending zig-zag line arrow
  static Widget insights({required Color color, double size = 26}) {
    return CustomPaint(
      size: Size.square(size),
      painter: _InsightsTrendPainter(color),
    );
  }

  /// 4. My Store: Storefront with scalloped awning, door, and window
  static Widget myStore({required Color color, double size = 26}) {
    return CustomPaint(
      size: Size.square(size),
      painter: _StorefrontPainter(color),
    );
  }

  // ---------------------------------------------------------------------------
  // ADMINISTRATOR ICONS
  // ---------------------------------------------------------------------------

  /// 1. Approvals: Shield outline with center checkmark + optional green count badge
  static Widget adminApprovals({
    required Color color,
    int pendingCount = 0,
    double size = 26,
  }) {
    Widget icon = CustomPaint(
      size: Size.square(size),
      painter: _AdminShieldCheckPainter(color),
    );

    if (pendingCount > 0) {
      return Stack(
        clipBehavior: Clip.none,
        children: [
          icon,
          Positioned(
            right: -6,
            top: -4,
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(
                color: Color(0xFF1B5E37),
                shape: BoxShape.circle,
              ),
              constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
              child: Center(
                child: Text(
                  pendingCount > 99 ? '99+' : '$pendingCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    height: 1.0,
                  ),
                ),
              ),
            ),
          ),
        ],
      );
    }
    return icon;
  }

  /// 2. Listings: Numbered list with lines (1, 2, 3 =)
  static Widget adminListings({required Color color, double size = 26}) {
    return CustomPaint(
      size: Size.square(size),
      painter: _AdminNumberedListPainter(color),
    );
  }

  /// 3. SDG Report: Document sheet with folded corner and horizontal lines
  static Widget adminSdgReport({required Color color, double size = 26}) {
    return CustomPaint(
      size: Size.square(size),
      painter: _AdminDocReportPainter(color),
    );
  }

  /// 4. Account: Two users / RBAC silhouettes
  static Widget adminAccounts({required Color color, double size = 26}) {
    return CustomPaint(
      size: Size.square(size),
      painter: _AdminTwoUsersPainter(color),
    );
  }
}

// =============================================================================
// PAINTER IMPLEMENTATIONS
// =============================================================================

class _ExploreCompassPainter extends CustomPainter {
  final Color color;
  _ExploreCompassPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final radius = w * 0.42;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Outer compass circle
    canvas.drawCircle(center, radius, paint);

    // Tilted diamond needle inside
    final needle = Path()
      ..moveTo(w * 0.65, h * 0.35)
      ..lineTo(w * 0.56, h * 0.56)
      ..lineTo(w * 0.35, h * 0.65)
      ..lineTo(w * 0.44, h * 0.44)
      ..close();
    canvas.drawPath(needle, paint);

    // Small center pivot dot
    final dotPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    canvas.drawCircle(center, 1.5, dotPaint);
  }

  @override
  bool shouldRepaint(covariant _ExploreCompassPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _TicketPassPainter extends CustomPainter {
  final Color color;
  _TicketPassPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final left = w * 0.08;
    final right = w * 0.92;
    final top = h * 0.24;
    final bottom = h * 0.76;
    final midY = h * 0.50;
    final notchRadius = h * 0.11;
    final cornerRadius = 2.5;

    final path = Path()
      ..moveTo(left + cornerRadius, top)
      ..lineTo(right - cornerRadius, top)
      ..quadraticBezierTo(right, top, right, top + cornerRadius)
      ..lineTo(right, midY - notchRadius)
      ..arcToPoint(
        Offset(right, midY + notchRadius),
        radius: Radius.circular(notchRadius),
        clockwise: false,
      )
      ..lineTo(right, bottom - cornerRadius)
      ..quadraticBezierTo(right, bottom, right - cornerRadius, bottom)
      ..lineTo(left + cornerRadius, bottom)
      ..quadraticBezierTo(left, bottom, left, bottom - cornerRadius)
      ..lineTo(left, midY + notchRadius)
      ..arcToPoint(
        Offset(left, midY - notchRadius),
        radius: Radius.circular(notchRadius),
        clockwise: false,
      )
      ..lineTo(left, top + cornerRadius)
      ..quadraticBezierTo(left, top, left + cornerRadius, top);

    canvas.drawPath(path, paint);

    // Vertical dashed line inside the ticket
    final dashX = w * 0.38;
    const dashCount = 4;
    final totalHeight = bottom - top - 6;
    final step = totalHeight / dashCount;
    for (int i = 0; i < dashCount; i++) {
      final startY = top + 4 + (i * step);
      final endY = startY + step * 0.5;
      canvas.drawLine(Offset(dashX, startY), Offset(dashX, endY), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TicketPassPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ImpactBarsPainter extends CustomPainter {
  final Color color;
  _ImpactBarsPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeJoin = StrokeJoin.round;

    final bottom = h * 0.84;
    final barWidth = w * 0.13;

    // 4 bars: short, medium-tall, medium-short, tall
    final bars = [
      Rect.fromLTRB(w * 0.12, h * 0.64, w * 0.12 + barWidth, bottom),
      Rect.fromLTRB(w * 0.33, h * 0.36, w * 0.33 + barWidth, bottom),
      Rect.fromLTRB(w * 0.54, h * 0.48, w * 0.54 + barWidth, bottom),
      Rect.fromLTRB(w * 0.75, h * 0.16, w * 0.75 + barWidth, bottom),
    ];

    for (final rect in bars) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(1.0)),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ImpactBarsPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _ProfileUserPainter extends CustomPainter {
  final Color color;
  _ProfileUserPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Head circle
    canvas.drawCircle(Offset(w * 0.5, h * 0.30), w * 0.17, paint);

    // Shoulder arch
    final shoulders = Path()
      ..moveTo(w * 0.18, h * 0.86)
      ..lineTo(w * 0.18, h * 0.72)
      ..quadraticBezierTo(w * 0.18, h * 0.56, w * 0.36, h * 0.56)
      ..lineTo(w * 0.64, h * 0.56)
      ..quadraticBezierTo(w * 0.82, h * 0.56, w * 0.82, h * 0.72)
      ..lineTo(w * 0.82, h * 0.86);

    canvas.drawPath(shoulders, paint);
  }

  @override
  bool shouldRepaint(covariant _ProfileUserPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _SurplusBoxPainter extends CustomPainter {
  final Color color;
  _SurplusBoxPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final top = Offset(w * 0.46, h * 0.12);
    final left = Offset(w * 0.12, h * 0.28);
    final right = Offset(w * 0.80, h * 0.28);
    final center = Offset(w * 0.46, h * 0.44);
    final bottomLeft = Offset(w * 0.12, h * 0.68);
    final bottomCenter = Offset(w * 0.46, h * 0.84);
    final rightMid = Offset(w * 0.80, h * 0.52);

    final boxPath = Path()
      ..moveTo(top.dx, top.dy)
      ..lineTo(right.dx, right.dy)
      ..lineTo(center.dx, center.dy)
      ..lineTo(left.dx, left.dy)
      ..close()
      ..moveTo(left.dx, left.dy)
      ..lineTo(bottomLeft.dx, bottomLeft.dy)
      ..lineTo(bottomCenter.dx, bottomCenter.dy)
      ..moveTo(center.dx, center.dy)
      ..lineTo(bottomCenter.dx, bottomCenter.dy)
      ..moveTo(right.dx, right.dy)
      ..lineTo(rightMid.dx, rightMid.dy);

    canvas.drawPath(boxPath, paint);

    canvas.drawLine(
      Offset(w * 0.29, h * 0.20),
      Offset(w * 0.63, h * 0.36),
      paint,
    );

    final checkPath = Path()
      ..moveTo(w * 0.58, h * 0.72)
      ..lineTo(w * 0.68, h * 0.82)
      ..lineTo(w * 0.88, h * 0.62);
    canvas.drawPath(checkPath, paint);
  }

  @override
  bool shouldRepaint(covariant _SurplusBoxPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _QrScannerPainter extends CustomPainter {
  final Color color;
  _QrScannerPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final l = w * 0.14;
    final r = w * 0.86;
    final t = h * 0.14;
    final b = h * 0.86;
    final arm = w * 0.20;

    final brackets = Path()
      ..moveTo(l, t + arm)
      ..lineTo(l, t)
      ..lineTo(l + arm, t)
      ..moveTo(r - arm, t)
      ..lineTo(r, t)
      ..lineTo(r, t + arm)
      ..moveTo(l, b - arm)
      ..lineTo(l, b)
      ..lineTo(l + arm, b)
      ..moveTo(r - arm, b)
      ..lineTo(r, b)
      ..lineTo(r, b - arm);

    canvas.drawPath(brackets, paint);

    canvas.drawLine(
      Offset(l, h * 0.50),
      Offset(r, h * 0.50),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _QrScannerPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _InsightsTrendPainter extends CustomPainter {
  final Color color;
  _InsightsTrendPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final line = Path()
      ..moveTo(w * 0.12, h * 0.76)
      ..lineTo(w * 0.40, h * 0.48)
      ..lineTo(w * 0.56, h * 0.64)
      ..lineTo(w * 0.86, h * 0.24);
    canvas.drawPath(line, paint);

    final arrowHead = Path()
      ..moveTo(w * 0.66, h * 0.24)
      ..lineTo(w * 0.86, h * 0.24)
      ..lineTo(w * 0.86, h * 0.44);
    canvas.drawPath(arrowHead, paint);
  }

  @override
  bool shouldRepaint(covariant _InsightsTrendPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _StorefrontPainter extends CustomPainter {
  final Color color;
  _StorefrontPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final awningTop = Path()
      ..moveTo(w * 0.16, h * 0.14)
      ..lineTo(w * 0.84, h * 0.14)
      ..lineTo(w * 0.88, h * 0.34)
      ..lineTo(w * 0.12, h * 0.34)
      ..close();
    canvas.drawPath(awningTop, paint);

    canvas.drawLine(Offset(w * 0.34, h * 0.14), Offset(w * 0.31, h * 0.34), paint);
    canvas.drawLine(Offset(w * 0.50, h * 0.14), Offset(w * 0.50, h * 0.34), paint);
    canvas.drawLine(Offset(w * 0.66, h * 0.14), Offset(w * 0.69, h * 0.34), paint);

    final scallopPath = Path()..moveTo(w * 0.12, h * 0.34);
    final step = (w * 0.76) / 4;
    for (int i = 0; i < 4; i++) {
      final endX = w * 0.12 + step * (i + 1);
      scallopPath.arcToPoint(
        Offset(endX, h * 0.34),
        radius: Radius.circular(step / 2),
        clockwise: false,
      );
    }
    canvas.drawPath(scallopPath, paint);

    final walls = Path()
      ..moveTo(w * 0.18, h * 0.42)
      ..lineTo(w * 0.18, h * 0.86)
      ..lineTo(w * 0.82, h * 0.86)
      ..lineTo(w * 0.82, h * 0.42);
    canvas.drawPath(walls, paint);

    final door = Path()
      ..moveTo(w * 0.28, h * 0.86)
      ..lineTo(w * 0.28, h * 0.56)
      ..lineTo(w * 0.46, h * 0.56)
      ..lineTo(w * 0.46, h * 0.86);
    canvas.drawPath(door, paint);

    canvas.drawRect(
      Rect.fromLTRB(w * 0.56, h * 0.56, w * 0.72, h * 0.72),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _StorefrontPainter oldDelegate) =>
      oldDelegate.color != color;
}

// -----------------------------------------------------------------------------
// ADMINISTRATOR PAINTERS
// -----------------------------------------------------------------------------

class _AdminShieldCheckPainter extends CustomPainter {
  final Color color;
  _AdminShieldCheckPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Shield path
    final shield = Path()
      ..moveTo(w * 0.50, h * 0.10)
      ..lineTo(w * 0.82, h * 0.22)
      ..lineTo(w * 0.82, h * 0.52)
      ..quadraticBezierTo(w * 0.82, h * 0.80, w * 0.50, h * 0.94)
      ..quadraticBezierTo(w * 0.18, h * 0.80, w * 0.18, h * 0.52)
      ..lineTo(w * 0.18, h * 0.22)
      ..close();
    canvas.drawPath(shield, paint);

    // Checkmark inside shield
    final check = Path()
      ..moveTo(w * 0.34, h * 0.52)
      ..lineTo(w * 0.46, h * 0.64)
      ..lineTo(w * 0.66, h * 0.40);
    canvas.drawPath(check, paint);
  }

  @override
  bool shouldRepaint(covariant _AdminShieldCheckPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _AdminNumberedListPainter extends CustomPainter {
  final Color color;
  _AdminNumberedListPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final strokePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round;

    final numStyle = TextStyle(
      color: color,
      fontSize: size.width * 0.28,
      fontWeight: FontWeight.bold,
      height: 1.0,
    );

    // Numbers: 1, 2, 3 on left
    const nums = ['1', '2', '3'];
    final yPositions = [h * 0.12, h * 0.42, h * 0.72];

    for (int i = 0; i < nums.length; i++) {
      final span = TextSpan(text: nums[i], style: numStyle);
      final tp = TextPainter(
        text: span,
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(w * 0.08, yPositions[i]));

      // Line next to number
      final lineY = yPositions[i] + (tp.height * 0.55);
      canvas.drawLine(
        Offset(w * 0.34, lineY),
        Offset(w * 0.92, lineY),
        strokePaint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _AdminNumberedListPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _AdminDocReportPainter extends CustomPainter {
  final Color color;
  _AdminDocReportPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.9
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final l = w * 0.18;
    final r = w * 0.82;
    final t = h * 0.12;
    final b = h * 0.88;
    final fold = w * 0.22;

    // Document with folded top-right corner
    final doc = Path()
      ..moveTo(l, t)
      ..lineTo(r - fold, t)
      ..lineTo(r, t + fold)
      ..lineTo(r, b)
      ..lineTo(l, b)
      ..close();
    canvas.drawPath(doc, paint);

    // Corner fold line
    final foldPath = Path()
      ..moveTo(r - fold, t)
      ..lineTo(r - fold, t + fold)
      ..lineTo(r, t + fold);
    canvas.drawPath(foldPath, paint);

    // Horizontal document lines
    final linePaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;

    final lineY = [h * 0.46, h * 0.58, h * 0.70];
    for (final y in lineY) {
      canvas.drawLine(Offset(l + 4, y), Offset(r - 4, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AdminDocReportPainter oldDelegate) =>
      oldDelegate.color != color;
}

class _AdminTwoUsersPainter extends CustomPainter {
  final Color color;
  _AdminTwoUsersPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Left user head
    canvas.drawCircle(Offset(w * 0.36, h * 0.30), w * 0.14, paint);

    // Left user shoulder
    final leftShoulders = Path()
      ..moveTo(w * 0.10, h * 0.84)
      ..lineTo(w * 0.10, h * 0.72)
      ..quadraticBezierTo(w * 0.10, h * 0.58, w * 0.26, h * 0.58)
      ..lineTo(w * 0.46, h * 0.58)
      ..quadraticBezierTo(w * 0.62, h * 0.58, w * 0.62, h * 0.72)
      ..lineTo(w * 0.62, h * 0.84);
    canvas.drawPath(leftShoulders, paint);

    // Right user head (slightly shifted and smaller)
    canvas.drawCircle(Offset(w * 0.68, h * 0.36), w * 0.12, paint);

    // Right user shoulder (offset behind)
    final rightShoulders = Path()
      ..moveTo(w * 0.62, h * 0.62)
      ..lineTo(w * 0.74, h * 0.62)
      ..quadraticBezierTo(w * 0.88, h * 0.62, w * 0.88, h * 0.74)
      ..lineTo(w * 0.88, h * 0.84);
    canvas.drawPath(rightShoulders, paint);
  }

  @override
  bool shouldRepaint(covariant _AdminTwoUsersPainter oldDelegate) =>
      oldDelegate.color != color;
}
