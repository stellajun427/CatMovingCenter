import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../game/cat.dart';
import 'cat_look.dart';

export 'cat_look.dart';

/// Draws the chibi cream-tabby cat with vector shapes.
///
/// All shapes are drawn in a 100-unit box (about one body length) and scaled.
/// The origin is the point between the cat's feet, or its scruff while held.
class CatArt {
  CatArt._();

  static final _fill = Paint()..style = PaintingStyle.fill;

  /// Coat being drawn right now.
  static CatLook _k = CatLook.cheese;
  static Color get _stripe => _k.stripe ?? const Color(0x00000000);

  /// Coat markings clipped to [area] (an oval body part). [spots] are the
  /// blob places for patched coats (calico, cow, tortie); shape patterns
  /// (paws, hearts, stars, dots, rainbow) spread over the area instead and
  /// are left off the head ([head]).
  static void _patches(Canvas c, Rect area, List<(Offset, double, int)> spots,
      {bool head = false}) {
    if (!_k.patches) return;
    final p = _k.pattern;
    final shape = p == CoatPattern.paws ||
        p == CoatPattern.hearts ||
        p == CoatPattern.stars ||
        p == CoatPattern.dots;
    if (head && shape) return;
    c.save();
    c.clipPath(Path()..addOval(area));
    switch (p) {
      case CoatPattern.cow:
        for (final (o, r, _) in spots) {
          _fill.color = _k.mark;
          c.drawOval(Rect.fromCenter(center: o, width: r * 2.5, height: r * 1.9), _fill);
        }
      case CoatPattern.tortie:
        for (final (o, r, which) in spots) {
          _fill.color = which == 0 ? _k.mark : _k.mark2;
          c.drawCircle(o, r, _fill);
          _fill.color = which == 0 ? _k.mark2 : _k.mark;
          c.drawCircle(o + Offset(r * 1.3, r * 0.6), r * 0.55, _fill);
        }
      case CoatPattern.rainbow:
        const bands = [
          Color(0xFFF7A1A1), Color(0xFFF9C98B), Color(0xFFF7E38A),
          Color(0xFFA8E3B5), Color(0xFFA9CFF5), Color(0xFFC9B3F0),
        ];
        final h = area.height / bands.length;
        for (var i = 0; i < bands.length; i++) {
          _fill.color = bands[i].withValues(alpha: 0.85);
          c.drawRect(Rect.fromLTWH(area.left, area.top + h * i, area.width, h + 0.5), _fill);
        }
      case CoatPattern.paws:
      case CoatPattern.hearts:
      case CoatPattern.stars:
      case CoatPattern.dots:
        const places = [
          (0.22, 0.32), (0.55, 0.22), (0.8, 0.45),
          (0.38, 0.62), (0.68, 0.74), (0.15, 0.78),
        ];
        final size = area.shortestSide * 0.16;
        _fill.color = _k.mark;
        for (final (fx, fy) in places) {
          final o = Offset(area.left + area.width * fx, area.top + area.height * fy);
          switch (p) {
            case CoatPattern.paws:
              _paw(c, o, size);
            case CoatPattern.hearts:
              _heart(c, o, size);
            case CoatPattern.stars:
              _star(c, o, size);
            default:
              c.drawCircle(o, size * 0.6, _fill);
          }
        }
      default:
        // Calico: the main and second colour.
        for (final (o, r, which) in spots) {
          _fill.color = which == 0 ? _k.mark : _k.mark2;
          c.drawCircle(o, r, _fill);
        }
    }
    c.restore();
    c.drawOval(area, _line);
  }

  static void _paw(Canvas c, Offset o, double s) {
    c.drawOval(Rect.fromCenter(center: o + Offset(0, s * 0.25), width: s * 0.95, height: s * 0.75), _fill);
    for (final dx in [-0.45, 0.0, 0.45]) {
      c.drawCircle(o + Offset(dx * s, -s * (dx == 0 ? 0.45 : 0.3)), s * 0.22, _fill);
    }
  }

  static void _heart(Canvas c, Offset o, double s) {
    final path = Path()
      ..moveTo(o.dx, o.dy + s * 0.45)
      ..cubicTo(o.dx - s * 0.9, o.dy - s * 0.1, o.dx - s * 0.45, o.dy - s * 0.75, o.dx, o.dy - s * 0.3)
      ..cubicTo(o.dx + s * 0.45, o.dy - s * 0.75, o.dx + s * 0.9, o.dy - s * 0.1, o.dx, o.dy + s * 0.45)
      ..close();
    c.drawPath(path, _fill);
  }

  static void _star(Canvas c, Offset o, double s) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final a = -math.pi / 2 + i * math.pi / 5;
      final r = i.isEven ? s * 0.6 : s * 0.26;
      final pt = o + Offset(math.cos(a) * r, math.sin(a) * r);
      if (i == 0) {
        path.moveTo(pt.dx, pt.dy);
      } else {
        path.lineTo(pt.dx, pt.dy);
      }
    }
    path.close();
    c.drawPath(path, _fill);
  }

  static final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..color = Palette.outline;

  static void draw(
    Canvas canvas, {
    required Offset anchor,
    required double size,
    required CatPose pose,
    CatFace face = CatFace.normal,
    double facing = 1,
    double walkPhase = 0,
    double time = 0,
    double swing = 0,
    double squash = 0,
    double hop = 0,
    CatLook look = CatLook.cheese,
  }) {
    _k = look;
    final u = size / 100;
    canvas.save();
    canvas.translate(anchor.dx, anchor.dy - hop * 22 * u);
    canvas.scale(u);
    _line.strokeWidth = 3.4;

    switch (pose) {
      case CatPose.held:
        canvas.scale(1.12);
        _held(canvas, face, time, swing, false);
        break;
      case CatPose.fall:
        canvas.translate(0, -95);
        canvas.scale(1.12);
        _held(canvas, face, time, swing, true);
        break;
      case CatPose.sleep:
        _ground(canvas);
        if (facing < 0) canvas.scale(-1, 1);
        _sleep(canvas, time);
        break;
      case CatPose.sit:
        _ground(canvas);
        if (facing < 0) canvas.scale(-1, 1);
        _sit(canvas, face, time);
        break;
      case CatPose.land:
        _ground(canvas);
        canvas.scale(1 + squash * 0.22, 1 - squash * 0.25);
        if (facing < 0) canvas.scale(-1, 1);
        _stand(canvas, face, 0, time, false);
        break;
      case CatPose.jump:
        if (facing < 0) canvas.scale(-1, 1);
        canvas.rotate(-0.12);
        _stand(canvas, face, 1.2, time, true);
        break;
      case CatPose.walk:
        _ground(canvas);
        if (facing < 0) canvas.scale(-1, 1);
        _stand(canvas, face, walkPhase, time, false, walking: true);
        break;
      case CatPose.stand:
        _ground(canvas);
        if (facing < 0) canvas.scale(-1, 1);
        _stand(canvas, face, 0, time, false);
        break;
    }
    canvas.restore();
  }

  /// Just the head, for the title screen (origin = head centre).
  static void drawHead(Canvas canvas, Offset center, double radius,
      {CatFace face = CatFace.normal,
      double tilt = 0,
      CatLook look = CatLook.cheese}) {
    _k = look;
    final u = radius / 27;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(tilt);
    canvas.scale(u);
    _line.strokeWidth = 3.4;
    _head(canvas, Offset.zero, 27, face, 0);
    canvas.restore();
  }

  static void _ground(Canvas canvas) {
    _fill.color = const Color(0x22000000);
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(0, 0), width: 70, height: 12),
        _fill);
  }

  static void _blob(Canvas c, Path p, Color color) {
    _fill.color = color;
    c.drawPath(p, _fill);
    c.drawPath(p, _line);
  }

  static void _oval(Canvas c, Rect r, Color color) {
    _fill.color = color;
    c.drawOval(r, _fill);
    c.drawOval(r, _line);
  }

  static void _leg(Canvas c, Offset top, double length, Color color,
      {double width = 11, double angle = 0}) {
    c.save();
    c.translate(top.dx, top.dy);
    c.rotate(angle);
    final r = RRect.fromRectAndRadius(
        Rect.fromLTWH(-width / 2, 0, width, length), Radius.circular(width / 2));
    _fill.color = color;
    c.drawRRect(r, _fill);
    c.drawRRect(r, _line);
    c.restore();
  }

  static void _tail(Canvas c, Path path) {
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 14
      ..color = Palette.outline;
    final fur = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 8
      ..color = _k.tail;
    c.drawPath(path, outline);
    c.drawPath(path, fur);
  }

  // --------------------------------------------------------------- poses

  static void _stand(Canvas c, CatFace face, double phase, double time,
      bool jumping,
      {bool walking = false}) {
    final bob = walking ? -math.sin(phase * 2).abs() * 2.2 : math.sin(time * 2) * 0.8;
    final sway = math.sin(time * 2.6) * 6;
    double lift(double k) => walking ? math.max(0, math.sin(phase + k)) * 5 : 0;
    double swingX(double k) => walking ? math.sin(phase + k) * 0.35 : 0;

    // Tail.
    _tail(
        c,
        Path()
          ..moveTo(-30, -34 + bob)
          ..quadraticBezierTo(-52, -44 + bob, -48 + sway * 0.4, -66 + bob)
          ..quadraticBezierTo(-46 + sway, -80 + bob, -38 + sway, -82 + bob));

    final legLen = jumping ? 25.0 : 22.0;
    // Far legs (slightly darker, behind the body).
    final far = Color.lerp(_k.legs, _k.stripe ?? Palette.outline, _k.stripe == null ? 0.12 : 0.35)!;
    _leg(c, Offset(-18, -22 + bob), legLen - lift(math.pi), far,
        angle: jumping ? 0.6 : swingX(math.pi));
    _leg(c, Offset(16, -22 + bob), legLen - lift(0), far,
        angle: jumping ? -0.6 : swingX(0));

    // Body.
    final body = Rect.fromCenter(
        center: Offset(-4, -32 + bob), width: 64, height: 36);
    _oval(c, body, _k.fur);
    _patches(c, body, const [(Offset(-22, -42), 13.0, 0), (Offset(10, -26), 10.0, 1)]);
    // Belly.
    _fill.color = _k.belly;
    c.drawOval(
        Rect.fromCenter(center: Offset(0, -22 + bob), width: 40, height: 14),
        _fill);
    // Back stripes.
    final stripe = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4
      ..color = _stripe;
    for (final x in [-20.0, -9.0, 2.0]) {
      c.drawLine(Offset(x, -49 + bob), Offset(x - 3, -40 + bob), stripe);
    }

    // Near legs.
    _leg(c, Offset(-26, -22 + bob), legLen - lift(0), _k.legs,
        angle: jumping ? 0.7 : swingX(0));
    _leg(c, Offset(10, -22 + bob), legLen - lift(math.pi), _k.legs,
        angle: jumping ? -0.7 : swingX(math.pi));

    _head(c, Offset(24, -58 + bob), 27, face, 0.22);
  }

  static void _sit(Canvas c, CatFace face, double time) {
    final breathe = math.sin(time * 2) * 0.9;
    final tailFlick = math.sin(time * 1.7) * 4;
    _tail(
        c,
        Path()
          ..moveTo(-26, -10)
          ..quadraticBezierTo(-34, 2, -6, 0)
          ..quadraticBezierTo(14, -1, 24 + tailFlick, -6));
    // Haunch.
    _oval(c, Rect.fromCenter(center: const Offset(-14, -16), width: 36, height: 30),
        _k.fur);
    // Body.
    final sitBody = Rect.fromCenter(
        center: Offset(-2, -32 + breathe), width: 46, height: 50);
    _oval(c, sitBody, _k.fur);
    _patches(c, sitBody, [(Offset(-18, -46 + breathe), 14.0, 0)]);
    _fill.color = _k.belly;
    c.drawOval(
        Rect.fromCenter(center: Offset(6, -28 + breathe), width: 22, height: 34),
        _fill);
    // Front paws.
    _leg(c, const Offset(4, -20), 20, _k.legs, width: 11);
    _leg(c, const Offset(15, -20), 20, _k.legs, width: 11);
    _head(c, Offset(8, -68 + breathe), 27, face, 0.12);
  }

  static void _sleep(Canvas c, double time) {
    final breathe = math.sin(time * 1.6) * 1.4;
    // Body loaf.
    final loaf = Rect.fromCenter(
        center: Offset(-6, -17 - breathe / 2), width: 70, height: 32 + breathe);
    _oval(c, loaf, _k.fur);
    _patches(c, loaf, const [(Offset(-30, -26), 14.0, 0), (Offset(-4, -32), 10.0, 1)]);
    final stripe = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 4
      ..color = _stripe;
    for (final x in [-26.0, -15.0, -4.0]) {
      c.drawLine(Offset(x, -31 - breathe), Offset(x - 2, -24 - breathe), stripe);
    }
    // Tail curled in front.
    _tail(
        c,
        Path()
          ..moveTo(-38, -10)
          ..quadraticBezierTo(-30, 4, 2, 2)
          ..quadraticBezierTo(16, 1, 22, -4));
    _head(c, const Offset(22, -22), 23, CatFace.sleepy, 0.18);
  }

  static void _held(
      Canvas c, CatFace face, double time, double swing, bool splayed) {
    c.rotate(swing);
    final kick = math.sin(time * 14) * (splayed ? 0 : 0.18);
    // Tail hanging down.
    _tail(
        c,
        Path()
          ..moveTo(0, 74)
          ..quadraticBezierTo(4 + math.sin(time * 3) * 6, 92, 14, 102));
    // Hind legs.
    _leg(c, const Offset(-10, 70), 20, _k.legs,
        angle: splayed ? 0.9 : 0.15 + kick);
    _leg(c, const Offset(10, 70), 20, _k.legs,
        angle: splayed ? -0.9 : -0.15 - kick);
    // Body dangling.
    const hang = Rect.fromLTRB(-19, 30, 19, 78);
    _oval(c, hang, _k.fur);
    _patches(c, hang, const [(Offset(-14, 44), 11.0, 0), (Offset(14, 66), 9.0, 1)]);
    _fill.color = _k.belly;
    c.drawOval(Rect.fromCenter(center: const Offset(0, 58), width: 22, height: 30),
        _fill);
    // Front paws.
    _leg(c, const Offset(-12, 40), 18, _k.legs,
        width: 10, angle: splayed ? 1.2 : 0.35 - kick);
    _leg(c, const Offset(12, 40), 18, _k.legs,
        width: 10, angle: splayed ? -1.2 : -0.35 + kick);
    _head(c, const Offset(0, 22), 26, face, 0);
  }

  // ---------------------------------------------------------------- head

  static void _head(Canvas c, Offset o, double r, CatFace face, double turn) {
    final fx = r * turn; // features shift toward the facing side
    // Ears.
    for (final side in [-1.0, 1.0]) {
      final ear = Path()
        ..moveTo(o.dx + side * r * 0.86, o.dy - r * 0.32)
        ..quadraticBezierTo(o.dx + side * r * 0.98, o.dy - r * 1.18,
            o.dx + side * r * 0.62, o.dy - r * 1.12)
        ..quadraticBezierTo(o.dx + side * r * 0.34, o.dy - r * 1.0,
            o.dx + side * r * 0.12, o.dy - r * 0.78)
        ..close();
      _blob(c, ear, _k.ear);
      final inner = Path()
        ..moveTo(o.dx + side * r * 0.72, o.dy - r * 0.5)
        ..quadraticBezierTo(o.dx + side * r * 0.8, o.dy - r * 0.98,
            o.dx + side * r * 0.6, o.dy - r * 0.95)
        ..quadraticBezierTo(o.dx + side * r * 0.4, o.dy - r * 0.85,
            o.dx + side * r * 0.32, o.dy - r * 0.72)
        ..close();
      _fill.color = _k.innerEar;
      c.drawPath(inner, _fill);
    }
    // Head (slightly wide, squishy).
    _oval(
        c,
        Rect.fromCenter(center: o, width: r * 2.15, height: r * 1.85),
        _k.fur);
    _patches(c, Rect.fromCenter(center: o, width: r * 2.15, height: r * 1.85), [
      (o + Offset(-r * 0.75, -r * 0.6), r * 0.62, 0),
      (o + Offset(r * 0.85, -r * 0.55), r * 0.5, 1),
    ], head: true);
    // Forehead stripes.
    final stripe = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.6
      ..color = _stripe;
    for (final dx in [-0.28, 0.0, 0.28]) {
      c.drawLine(Offset(o.dx + fx + dx * r, o.dy - r * 0.86),
          Offset(o.dx + fx + dx * r * 0.85, o.dy - r * 0.6), stripe);
    }
    // Muzzle.
    _fill.color = _k.muzzle;
    c.drawOval(
        Rect.fromCenter(
            center: Offset(o.dx + fx, o.dy + r * 0.38),
            width: r * 0.95,
            height: r * 0.62),
        _fill);
    // Blush.
    _fill.color = Palette.blush.withValues(alpha: 0.75);
    for (final side in [-1.0, 1.0]) {
      c.drawOval(
          Rect.fromCenter(
              center: Offset(o.dx + fx + side * r * 0.62, o.dy + r * 0.3),
              width: r * 0.36,
              height: r * 0.2),
          _fill);
    }

    // Eyes.
    final eyeY = o.dy + r * 0.02;
    final eyeDx = r * 0.4;
    final dark = Paint()..color = _k.eye;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.4
      ..color = _k.eye;
    for (final side in [-1.0, 1.0]) {
      final e = Offset(o.dx + fx + side * eyeDx, eyeY);
      switch (face) {
        case CatFace.normal:
          c.drawOval(
              Rect.fromCenter(center: e, width: r * 0.24, height: r * 0.32),
              dark);
          c.drawCircle(e + Offset(-r * 0.04, -r * 0.07), r * 0.06,
              Paint()..color = Colors.white);
          break;
        case CatFace.surprised:
          c.drawCircle(e, r * 0.18, dark);
          c.drawCircle(e + Offset(-r * 0.05, -r * 0.06), r * 0.07,
              Paint()..color = Colors.white);
          c.drawCircle(e + Offset(r * 0.05, r * 0.05), r * 0.03,
              Paint()..color = Colors.white);
          break;
        case CatFace.happy:
          c.drawArc(Rect.fromCenter(center: e + Offset(0, r * 0.06), width: r * 0.3, height: r * 0.26),
              math.pi, math.pi, false, stroke);
          break;
        case CatFace.sleepy:
        case CatFace.blink:
          c.drawArc(Rect.fromCenter(center: e - Offset(0, r * 0.04), width: r * 0.3, height: r * 0.22),
              0.15, math.pi - 0.3, false, stroke);
          break;
      }
    }

    // Nose + mouth.
    final nose = Offset(o.dx + fx, o.dy + r * 0.24);
    _fill.color = Palette.catNose;
    c.drawPath(
        Path()
          ..moveTo(nose.dx - r * 0.09, nose.dy - r * 0.04)
          ..lineTo(nose.dx + r * 0.09, nose.dy - r * 0.04)
          ..lineTo(nose.dx, nose.dy + r * 0.06)
          ..close(),
        _fill);
    final mouth = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.6
      ..color = Palette.outline;
    if (face == CatFace.surprised) {
      c.drawOval(
          Rect.fromCenter(
              center: nose + Offset(0, r * 0.22), width: r * 0.16, height: r * 0.2),
          mouth);
    } else {
      final m = nose + Offset(0, r * 0.07);
      c.drawPath(
          Path()
            ..moveTo(m.dx - r * 0.2, m.dy + r * 0.06)
            ..quadraticBezierTo(m.dx - r * 0.1, m.dy + r * 0.18, m.dx, m.dy)
            ..quadraticBezierTo(m.dx + r * 0.1, m.dy + r * 0.18, m.dx + r * 0.2, m.dy + r * 0.06),
          mouth);
    }
    // Whiskers.
    final whisker = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.8
      ..color = Palette.outline.withValues(alpha: 0.7);
    for (final side in [-1.0, 1.0]) {
      for (final k in [-0.06, 0.1]) {
        c.drawLine(
          Offset(o.dx + fx + side * r * 0.82, o.dy + r * (0.32 + k)),
          Offset(o.dx + fx + side * r * 1.18, o.dy + r * (0.26 + k * 1.6)),
          whisker,
        );
      }
    }
  }
}
