import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';

/// Motif zellige marocain (étoiles à 8 branches + losanges),
/// signature visuelle de l'application.
class ZelligePainter extends CustomPainter {
  ZelligePainter({
    required this.color,
    this.cell = 44,
    this.strokeWidth = 1,
  });

  final Color color;
  final double cell;
  final double strokeWidth;

  /// Étoile à 8 branches (khatam) : deux carrés superposés.
  static Path starPath(Offset c, double r) {
    final path = Path();
    for (var i = 0; i < 16; i++) {
      final angle = -math.pi / 2 + i * math.pi / 8;
      final rad = i.isEven ? r : r * 0.765;
      final x = c.dx + rad * math.cos(angle);
      final y = c.dy + rad * math.sin(angle);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    path.close();
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final r = cell * 0.34;
    for (double y = 0; y < size.height + cell; y += cell) {
      for (double x = 0; x < size.width + cell; x += cell) {
        final c = Offset(x, y);
        canvas.drawPath(starPath(c, r), paint);
        canvas.drawCircle(c, r * 0.34, paint);
      }
    }
    final d = cell * 0.14;
    for (double y = cell / 2; y < size.height + cell; y += cell) {
      for (double x = cell / 2; x < size.width + cell; x += cell) {
        final p = Path()
          ..moveTo(x, y - d)
          ..lineTo(x + d, y)
          ..lineTo(x, y + d)
          ..lineTo(x - d, y)
          ..close();
        canvas.drawPath(p, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant ZelligePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.cell != cell;
}

/// Logo : carreau Majorelle, étoile safran, coche blanche.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.size = 64});

  final double size;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(),
    );
  }
}

class _LogoPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(rect, Radius.circular(size.width * 0.26));
    canvas.drawRRect(rr, Paint()..color = AppColors.majorelle);
    canvas.save();
    canvas.clipRRect(rr);
    ZelligePainter(color: Colors.white.fade(0.09), cell: size.width * 0.5)
        .paint(canvas, size);
    canvas.restore();

    final c = rect.center;
    final r = size.width * 0.33;
    canvas.drawPath(
      ZelligePainter.starPath(c, r),
      Paint()..color = AppColors.saffron,
    );
    canvas.drawCircle(c, r * 0.58, Paint()..color = AppColors.majorelle);
    final check = Path()
      ..moveTo(c.dx - r * 0.28, c.dy + r * 0.02)
      ..lineTo(c.dx - r * 0.06, c.dy + r * 0.24)
      ..lineTo(c.dx + r * 0.32, c.dy - r * 0.2);
    canvas.drawPath(
      check,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = size.width * 0.065
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Carte « héros » bleu Majorelle avec motif zellige.
class HeroCard extends StatelessWidget {
  const HeroCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(22),
  });

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.majorelle, AppColors.majorelleDeep],
          ),
        ),
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: ZelligePainter(
                  color: Colors.white.fade(0.07),
                  cell: 46,
                ),
              ),
            ),
            Positioned(
              right: -50,
              top: -50,
              child: Container(
                width: 170,
                height: 170,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: AppColors.saffron.fade(0.16),
                ),
              ),
            ),
            Padding(padding: padding, child: child),
          ],
        ),
      ),
    );
  }
}

/// Coins de cadrage (viseur caméra / détection).
class CornerFramePainter extends CustomPainter {
  CornerFramePainter({
    this.color = Colors.white,
    this.stroke = 3,
    this.length = 28,
    this.radius = 14,
  });

  final Color color;
  final double stroke;
  final double length;
  final double radius;

  static void drawCorners(
    Canvas canvas,
    Rect r,
    Paint p,
    double len,
  ) {
    final l = math.min(len, math.min(r.width, r.height) / 2.5);
    canvas.drawLine(r.topLeft, r.topLeft + Offset(l, 0), p);
    canvas.drawLine(r.topLeft, r.topLeft + Offset(0, l), p);
    canvas.drawLine(r.topRight, r.topRight + Offset(-l, 0), p);
    canvas.drawLine(r.topRight, r.topRight + Offset(0, l), p);
    canvas.drawLine(r.bottomLeft, r.bottomLeft + Offset(l, 0), p);
    canvas.drawLine(r.bottomLeft, r.bottomLeft + Offset(0, -l), p);
    canvas.drawLine(r.bottomRight, r.bottomRight + Offset(-l, 0), p);
    canvas.drawLine(r.bottomRight, r.bottomRight + Offset(0, -l), p);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = color
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    drawCorners(canvas, (Offset.zero & size).deflate(stroke), p, length);
  }

  @override
  bool shouldRepaint(covariant CornerFramePainter oldDelegate) =>
      oldDelegate.color != color;
}
