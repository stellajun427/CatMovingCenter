import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';

/// Sky, drifting clouds and rolling hills behind the house.
class SceneryArt {
  SceneryArt._();

  static void draw(Canvas canvas, Size size, double time, {double horizon = 0.62}) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Palette.skyTop, Palette.skyBottom],
        ).createShader(rect),
    );

    // Sun glow.
    canvas.drawCircle(
      Offset(size.width * 0.84, size.height * 0.1),
      size.width * 0.16,
      Paint()..color = const Color(0x55FFF0B0),
    );
    canvas.drawCircle(
      Offset(size.width * 0.84, size.height * 0.1),
      size.width * 0.08,
      Paint()..color = const Color(0xCCFFE88A),
    );

    // Clouds drift slowly and wrap around.
    final clouds = [
      (0.10, 0.12, 1.0, 9.0),
      (0.55, 0.06, 0.7, 6.0),
      (0.80, 0.24, 0.85, 7.5),
      (0.30, 0.30, 0.6, 5.0),
    ];
    for (final (x, y, scale, speed) in clouds) {
      final w = size.width * 0.28 * scale;
      final span = size.width + w * 2;
      final cx = (x * size.width + time * speed) % span - w;
      _cloud(canvas, Offset(cx, size.height * y), w);
    }

    // Hills.
    final hy = size.height * horizon;
    final back = Path()
      ..moveTo(0, hy)
      ..quadraticBezierTo(size.width * 0.25, hy - size.height * 0.08,
          size.width * 0.55, hy - size.height * 0.02)
      ..quadraticBezierTo(size.width * 0.8, hy - size.height * 0.08,
          size.width, hy - size.height * 0.03)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(back, Paint()..color = Palette.hillBack);
    final front = Path()
      ..moveTo(0, hy + size.height * 0.05)
      ..quadraticBezierTo(size.width * 0.4, hy - size.height * 0.02,
          size.width, hy + size.height * 0.06)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(front, Paint()..color = Palette.hillFront);

    // Grass tufts and little flowers.
    final rnd = math.Random(7);
    final tuft = Paint()
      ..color = Palette.grassDot
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 26; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = hy + size.height * 0.07 + rnd.nextDouble() * (size.height - hy);
      canvas.drawLine(Offset(x, y), Offset(x - 3, y - 6), tuft);
      canvas.drawLine(Offset(x + 3, y), Offset(x + 5, y - 6), tuft);
      if (i % 4 == 0) {
        canvas.drawCircle(Offset(x + 10, y - 3), 3,
            Paint()..color = i % 8 == 0 ? Palette.pink : Palette.yellow);
      }
    }
  }

  static void _cloud(Canvas canvas, Offset left, double w) {
    final p = Paint()..color = Palette.cloud.withValues(alpha: 0.92);
    final h = w * 0.32;
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(left.dx, left.dy, w, h), Radius.circular(h / 2)),
        p);
    canvas.drawCircle(Offset(left.dx + w * 0.35, left.dy + h * 0.1), h * 0.55, p);
    canvas.drawCircle(Offset(left.dx + w * 0.62, left.dy), h * 0.7, p);
  }
}
