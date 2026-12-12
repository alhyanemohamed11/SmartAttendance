import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import 'zellige.dart';

class _Seat {
  const _Seat({
    required this.head,
    required this.r,
    required this.hijab,
    required this.skin,
    required this.hair,
    required this.shirt,
    required this.scarf,
  });

  final Offset head;
  final double r;
  final bool hijab;
  final Color skin;
  final Color hair;
  final Color shirt;
  final Color scarf;
}

/// Salle de classe stylisée (simule l'aperçu caméra en semaine 1).
/// 20 étudiants visibles répartis sur 3 rangées avec perspective.
class ClassroomPainter extends CustomPainter {
  ClassroomPainter({this.variant = 0});

  final int variant;

  static const List<Color> _skins = [
    Color(0xFFE2B48E),
    Color(0xFFC98F66),
    Color(0xFF8E5B3D),
    Color(0xFFF0C9A4),
    Color(0xFFA8714E),
  ];
  static const List<Color> _hairs = [
    Color(0xFF1E1A18),
    Color(0xFF3A2A20),
    Color(0xFF2B2B2B),
    Color(0xFF5A3B28),
  ];
  static const List<Color> _shirts = [
    Color(0xFF3E5C76),
    Color(0xFF8C4A3B),
    Color(0xFF5B6B3A),
    Color(0xFFD1B07A),
    Color(0xFF4A4458),
    Color(0xFF2F6E73),
    Color(0xFFB9785A),
  ];
  static const List<Color> _scarves = [
    Color(0xFF6C4A7E),
    Color(0xFF2E5E8C),
    Color(0xFFB4536A),
    Color(0xFF4F7360),
  ];

  /// (position verticale relative, nombre de places, rayon relatif)
  static const List<(double, int, double)> _rows = [
    (0.42, 7, 0.030),
    (0.60, 7, 0.040),
    (0.80, 6, 0.054),
  ];

  static int get faceCount => _rows.fold(0, (sum, r) => sum + r.$2);

  static List<_Seat> _seats(Size size, int variant) {
    final out = <_Seat>[];
    var k = 0;
    for (final row in _rows) {
      final y = size.height * row.$1;
      final n = row.$2;
      final r = size.width * row.$3;
      final margin = size.width * 0.09;
      final step = (size.width - 2 * margin) / (n - 1);
      for (var i = 0; i < n; i++) {
        final jitter = (((k * 37 + variant * 11) % 9) - 4) * size.width * 0.003;
        final x = margin + step * i + jitter;
        out.add(
          _Seat(
            head: Offset(x, y - r * 0.6),
            r: r,
            hijab: k % 4 == 1,
            skin: _skins[(k + variant) % _skins.length],
            hair: _hairs[k % _hairs.length],
            shirt: _shirts[(k * 3 + variant) % _shirts.length],
            scarf: _scarves[k % _scarves.length],
          ),
        );
        k++;
      }
    }
    return out;
  }

  /// Rectangles des visages (utilisés par l'animation de détection).
  static List<Rect> faceRects(Size size) => [
    for (final s in _seats(size, 0))
      Rect.fromCenter(center: s.head, width: s.r * 2.5, height: s.r * 2.9),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    // Mur
    canvas.drawRect(
      full,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF45404C), Color(0xFF2A2730)],
        ).createShader(full),
    );
    // Fenêtre (lumière du jour)
    final win = Rect.fromLTWH(
      size.width * 0.86,
      size.height * 0.06,
      size.width * 0.18,
      size.height * 0.3,
    );
    canvas.drawRect(
      win,
      Paint()
        ..shader = LinearGradient(
          colors: [
            const Color(0xFFFFE7B0).fade(0.55),
            const Color(0xFFFFE7B0).fade(0.05),
          ],
        ).createShader(win),
    );
    // Tableau
    final board = Rect.fromLTWH(
      size.width * 0.16,
      size.height * 0.07,
      size.width * 0.62,
      size.height * 0.2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(board.inflate(5), const Radius.circular(6)),
      Paint()..color = const Color(0xFF7A6A58),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(board, const Radius.circular(4)),
      Paint()..color = const Color(0xFF26443A),
    );
    final chalk = Paint()
      ..color = Colors.white.fade(0.38)
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 3; i++) {
      final y = board.top + board.height * (0.28 + i * 0.22);
      canvas.drawLine(
        Offset(board.left + board.width * 0.08, y),
        Offset(board.left + board.width * (0.55 - i * 0.12), y),
        chalk,
      );
    }
    final star = ZelligePainter.starPath(
      Offset(board.right - board.width * 0.16, board.center.dy),
      board.height * 0.28,
    );
    canvas.drawPath(star, chalk..style = PaintingStyle.stroke);

    // Sol
    canvas.drawRect(
      Rect.fromLTWH(0, size.height * 0.66, size.width, size.height * 0.34),
      Paint()..color = const Color(0xFF221F25),
    );

    // Étudiants + tables, rangée par rangée (du fond vers l'avant)
    final seats = _seats(size, variant);
    var k = 0;
    for (final row in _rows) {
      for (var i = 0; i < row.$2; i++) {
        _drawStudent(canvas, seats[k]);
        k++;
      }
      final y = size.height * row.$1;
      final r = size.width * row.$3;
      final desk = Rect.fromLTRB(
        size.width * 0.03,
        y + r * 0.9,
        size.width * 0.97,
        y + r * 2.3,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(desk, Radius.circular(r * 0.3)),
        Paint()..color = const Color(0xFF6E5240),
      );
      canvas.drawRect(
        Rect.fromLTWH(desk.left, desk.top, desk.width, r * 0.2),
        Paint()..color = const Color(0xFF8A6A52),
      );
    }

    // Vignettage
    canvas.drawRect(
      full,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.transparent, Colors.black.fade(0.45)],
          stops: const [0.55, 1.0],
        ).createShader(full),
    );
  }

  void _drawStudent(Canvas canvas, _Seat s) {
    final r = s.r;
    final body = RRect.fromRectAndCorners(
      Rect.fromCenter(
        center: s.head + Offset(0, r * 2.0),
        width: r * 3.0,
        height: r * 2.4,
      ),
      topLeft: Radius.circular(r * 1.2),
      topRight: Radius.circular(r * 1.2),
    );
    canvas.drawRRect(body, Paint()..color = s.hijab ? s.scarf : s.shirt);
    if (s.hijab) {
      canvas.drawOval(
        Rect.fromCenter(
          center: s.head + Offset(0, r * 0.1),
          width: r * 2.5,
          height: r * 2.8,
        ),
        Paint()..color = s.scarf,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: s.head + Offset(0, r * 0.15),
          width: r * 1.55,
          height: r * 1.85,
        ),
        Paint()..color = s.skin,
      );
    } else {
      canvas.drawOval(
        Rect.fromCenter(center: s.head, width: r * 1.8, height: r * 2.1),
        Paint()..color = s.skin,
      );
      final hair = Path()
        ..addArc(
          Rect.fromCenter(
            center: s.head - Offset(0, r * 0.18),
            width: r * 1.95,
            height: r * 1.9,
          ),
          math.pi,
          math.pi,
        )
        ..close();
      canvas.drawPath(hair, Paint()..color = s.hair);
    }
  }

  @override
  bool shouldRepaint(covariant ClassroomPainter oldDelegate) =>
      oldDelegate.variant != variant;
}

/// Portrait pour l'enrôlement (un ou deux visages).
class PortraitPainter extends CustomPainter {
  PortraitPainter({this.deuxVisages = false, this.guideColor = Colors.white});

  final bool deuxVisages;
  final Color guideColor;

  @override
  void paint(Canvas canvas, Size size) {
    final full = Offset.zero & size;
    canvas.drawRect(
      full,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5A5466), Color(0xFF2E2A35)],
        ).createShader(full),
    );
    if (deuxVisages) {
      _person(
        canvas,
        Offset(size.width * 0.8, size.height * 0.5),
        size.width * 0.13,
        const Color(0xFFC98F66),
        const Color(0xFF8C4A3B),
      );
    }
    _person(
      canvas,
      Offset(size.width * 0.5, size.height * 0.46),
      size.width * 0.2,
      const Color(0xFFE2B48E),
      const Color(0xFF2F6E73),
    );

    // Guide ovale en pointillés
    final oval = Rect.fromCenter(
      center: Offset(size.width * 0.5, size.height * 0.45),
      width: size.width * 0.56,
      height: size.height * 0.62,
    );
    final path = Path()..addOval(oval);
    final p = Paint()
      ..color = guideColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (final metric in path.computeMetrics()) {
      double d = 0;
      while (d < metric.length) {
        canvas.drawPath(metric.extractPath(d, d + 14), p);
        d += 24;
      }
    }
  }

  void _person(Canvas canvas, Offset head, double r, Color skin, Color shirt) {
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromCenter(
          center: head + Offset(0, r * 2.4),
          width: r * 3.6,
          height: r * 2.6,
        ),
        topLeft: Radius.circular(r * 1.4),
        topRight: Radius.circular(r * 1.4),
      ),
      Paint()..color = shirt,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: head + Offset(0, r * 1.1),
        width: r * 0.8,
        height: r * 0.8,
      ),
      Paint()..color = skin,
    );
    canvas.drawOval(
      Rect.fromCenter(center: head, width: r * 1.7, height: r * 2.1),
      Paint()..color = skin,
    );
    canvas.drawPath(
      Path()
        ..addArc(
          Rect.fromCenter(
            center: head - Offset(0, r * 0.2),
            width: r * 1.85,
            height: r * 1.8,
          ),
          math.pi,
          math.pi,
        )
        ..close(),
      Paint()..color = const Color(0xFF2B2B2B),
    );
  }

  @override
  bool shouldRepaint(covariant PortraitPainter oldDelegate) =>
      oldDelegate.deuxVisages != deuxVisages ||
      oldDelegate.guideColor != guideColor;
}

/// Ligne de balayage + cadres de détection (écran « Analyse »).
class DetectionOverlayPainter extends CustomPainter {
  DetectionOverlayPainter({
    required this.scan,
    required this.showScanLine,
    required this.verifyIndices,
  });

  /// Position de la ligne de balayage (0 → haut, 1 → bas).
  final double scan;
  final bool showScanLine;
  final Set<int> verifyIndices;

  @override
  void paint(Canvas canvas, Size size) {
    final scanY = size.height * scan;
    final rects = ClassroomPainter.faceRects(size);
    for (var i = 0; i < rects.length; i++) {
      final r = rects[i];
      if (scanY < r.center.dy) continue;
      final t = ((scanY - r.center.dy) / 40).clamp(0.0, 1.0).toDouble();
      final base = verifyIndices.contains(i)
          ? AppColors.saffron
          : AppColors.palmBright;
      final p = Paint()
        ..color = base.fade(t)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      final rr = r.inflate(4 * (1 - t));
      CornerFramePainter.drawCorners(canvas, rr, p, rr.width * 0.3);
      canvas.drawRect(rr, Paint()..color = base.fade(0.10 * t));
    }
    if (!showScanLine) return;
    final band = Rect.fromLTWH(0, scanY - 60, size.width, 60);
    canvas.drawRect(
      band,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFF7D93FF).fade(0),
            const Color(0xFF7D93FF).fade(0.35),
          ],
        ).createShader(band),
    );
    canvas.drawLine(
      Offset(0, scanY),
      Offset(size.width, scanY),
      Paint()
        ..color = const Color(0xFFBFCBFF)
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant DetectionOverlayPainter oldDelegate) =>
      oldDelegate.scan != scan || oldDelegate.showScanLine != showScanLine;
}
