import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../game/house_geometry.dart';
import '../game/room.dart';

/// The dollhouse: roof, frame and the cut-away room the cat lives in.
class HouseArt {
  HouseArt._();

  static Paint _outline(double w) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = w
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..color = Palette.outline;

  /// Everything behind the furniture: outside shell, wallpaper and floor.
  static void drawBack(Canvas canvas, HouseGeometry g, double time,
      {bool showGrid = false}) {
    final w = g.body.width;
    final lw = math.max(2.0, w * 0.008);

    // Ground shadow.
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(g.body.center.dx, g.body.bottom + w * 0.015),
            width: w * 1.12,
            height: w * 0.09),
        Paint()..color = const Color(0x26000000));

    // Chimney (behind the roof).
    final chimney = RRect.fromRectAndRadius(
        Rect.fromLTWH(g.body.left + w * 0.68, g.roofPeak.dy + w * 0.06,
            w * 0.11, w * 0.2),
        Radius.circular(w * 0.02));
    canvas.drawRRect(chimney, Paint()..color = Palette.chimney);
    canvas.drawRRect(chimney, _outline(lw));
    // A little puff of smoke.
    for (var i = 0; i < 3; i++) {
      final t = (time * 0.35 + i / 3) % 1.0;
      final p = Offset(chimney.center.dx + math.sin(t * 6 + i) * w * 0.02,
          chimney.top - t * w * 0.16);
      canvas.drawCircle(p, w * (0.018 + t * 0.025),
          Paint()..color = Colors.white.withValues(alpha: 0.75 * (1 - t)));
    }

    // House body.
    final bodyR =
        RRect.fromRectAndRadius(g.body, Radius.circular(w * 0.045));
    canvas.drawRRect(bodyR, Paint()..color = Palette.wallOutside);
    canvas.drawRRect(bodyR, _outline(lw));

    // Interior: wallpaper.
    final inner = RRect.fromRectAndRadius(g.interior, Radius.circular(w * 0.025));
    canvas.save();
    canvas.clipRRect(inner);
    canvas.drawRect(g.backWall, Paint()..color = Palette.wallpaper);
    final dot = Paint()..color = Palette.wallpaperDot;
    final step = w * 0.06;
    var row = 0;
    for (var y = g.backWall.top + step * 0.5; y < g.backWall.bottom; y += step) {
      final off = row.isEven ? 0.0 : step / 2;
      for (var x = g.backWall.left + off; x < g.backWall.right; x += step) {
        // tiny rounded hearts-ish dots: two circles
        canvas.drawCircle(Offset(x, y), w * 0.008, dot);
      }
      row++;
    }

    _window(canvas, g, w, lw, time);
    _picture(canvas, g, w, lw);

    // Floor.
    canvas.drawRect(g.floor, Paint()..color = Palette.floor);
    final plank = Paint()
      ..color = Palette.floorLine
      ..strokeWidth = math.max(1.0, w * 0.004);
    final rows = 7;
    for (var i = 1; i < rows; i++) {
      final y = g.floor.top + g.floor.height * i / rows;
      canvas.drawLine(Offset(g.floor.left, y), Offset(g.floor.right, y), plank);
    }
    for (var i = 0; i < rows; i++) {
      final y0 = g.floor.top + g.floor.height * i / rows;
      final y1 = g.floor.top + g.floor.height * (i + 1) / rows;
      final shift = (i * 0.37) % 1.0;
      for (var k = 0; k < 3; k++) {
        final x = g.floor.left + g.floor.width * ((shift + k / 3) % 1.0);
        canvas.drawLine(Offset(x, y0), Offset(x, y1), plank);
      }
    }
    // Skirting board.
    final skirt = Rect.fromLTWH(g.backWall.left, g.backWall.bottom - w * 0.022,
        g.backWall.width, w * 0.026);
    canvas.drawRect(skirt, Paint()..color = Palette.skirting);
    canvas.drawLine(skirt.topLeft, skirt.topRight, _outline(lw * 0.6));
    canvas.drawLine(skirt.bottomLeft, skirt.bottomRight, _outline(lw * 0.6));

    if (showGrid) {
      final gp = Paint()
        ..color = Colors.white.withValues(alpha: 0.55)
        ..strokeWidth = math.max(1.0, w * 0.004);
      for (var x = 1; x < Room.cols; x++) {
        final sx = g.floor.left + x * g.cellW;
        _dashed(canvas, Offset(sx, g.floor.top), Offset(sx, g.floor.bottom), gp);
      }
      for (var y = 1; y < Room.rows; y++) {
        final sy = g.floor.top + y * g.cellH;
        _dashed(canvas, Offset(g.floor.left, sy), Offset(g.floor.right, sy), gp);
      }
    }

    // Soft inner shadow along the top and sides for depth.
    canvas.drawRect(
        Rect.fromLTWH(g.interior.left, g.interior.top, g.interior.width, w * 0.05),
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [const Color(0x33000000), const Color(0x00000000)],
          ).createShader(Rect.fromLTWH(
              g.interior.left, g.interior.top, g.interior.width, w * 0.05)));
    canvas.restore();
    canvas.drawRRect(inner, _outline(lw));
  }

  /// Things in front of the room: the roof and the front sill.
  static void drawFront(Canvas canvas, HouseGeometry g) {
    final w = g.body.width;
    final lw = math.max(2.0, w * 0.008);

    // Front sill under the floor.
    final sill = RRect.fromRectAndRadius(
        Rect.fromLTRB(g.body.left + w * 0.02, g.interior.bottom,
            g.body.right - w * 0.02, g.body.bottom - w * 0.012),
        Radius.circular(w * 0.015));
    canvas.drawRRect(sill, Paint()..color = Palette.wallFrame);
    canvas.drawRRect(sill, _outline(lw * 0.7));

    // Roof.
    final r = w * 0.05;
    final roof = Path()
      ..moveTo(g.roofLeft.dx + r, g.roofLeft.dy + r * 0.4)
      ..quadraticBezierTo(g.roofLeft.dx - r * 0.4, g.roofLeft.dy + r * 0.2,
          g.roofLeft.dx + r * 0.3, g.roofLeft.dy - r * 0.6)
      ..lineTo(g.roofPeak.dx - r, g.roofPeak.dy + r * 0.6)
      ..quadraticBezierTo(g.roofPeak.dx, g.roofPeak.dy - r * 0.3,
          g.roofPeak.dx + r, g.roofPeak.dy + r * 0.6)
      ..lineTo(g.roofRight.dx - r * 0.3, g.roofRight.dy - r * 0.6)
      ..quadraticBezierTo(g.roofRight.dx + r * 0.4, g.roofRight.dy + r * 0.2,
          g.roofRight.dx - r, g.roofRight.dy + r * 0.4)
      ..close();
    canvas.drawPath(roof, Paint()..color = Palette.roof);
    // Scalloped shingle rows.
    canvas.save();
    canvas.clipPath(roof);
    final shingle = _outline(lw * 0.55)..color = Palette.roofDark;
    final top = g.roofPeak.dy;
    final bottom = g.roofLeft.dy;
    final rowH = (bottom - top) / 4.2;
    final sc = w * 0.06;
    for (var y = top + rowH; y < bottom + rowH; y += rowH) {
      final path = Path();
      for (var x = g.roofLeft.dx - sc; x < g.roofRight.dx + sc; x += sc) {
        path.addArc(Rect.fromCenter(center: Offset(x, y - sc * 0.25), width: sc, height: sc * 0.8),
            0, math.pi);
      }
      canvas.drawPath(path, shingle);
    }
    canvas.restore();
    canvas.drawPath(roof, _outline(lw));

    // Round attic window with a tiny paw sign.
    final attic = Offset(g.roofPeak.dx, g.roofPeak.dy + (bottom - top) * 0.58);
    final ar = w * 0.075;
    canvas.drawCircle(attic, ar, Paint()..color = Palette.wallOutside);
    canvas.drawCircle(attic, ar, _outline(lw));
    final paw = Paint()..color = Palette.roofDark;
    canvas.drawOval(
        Rect.fromCenter(center: attic + Offset(0, ar * 0.18), width: ar * 0.8, height: ar * 0.62),
        paw);
    for (final t in [-1.0, -0.35, 0.35, 1.0]) {
      canvas.drawCircle(
          attic + Offset(t * ar * 0.42, -ar * 0.35 - (t.abs() < 0.5 ? ar * 0.12 : 0)),
          ar * 0.15,
          paw);
    }
  }

  static void _window(Canvas canvas, HouseGeometry g, double w, double lw, double time) {
    final win = Rect.fromCenter(
        center: Offset(g.backWall.left + g.backWall.width * 0.28,
            g.backWall.top + g.backWall.height * 0.44),
        width: w * 0.24,
        height: g.backWall.height * 0.52);
    final rr = RRect.fromRectAndCorners(win,
        topLeft: Radius.circular(win.width / 2),
        topRight: Radius.circular(win.width / 2),
        bottomLeft: Radius.circular(w * 0.015),
        bottomRight: Radius.circular(w * 0.015));
    canvas.drawRRect(rr, Paint()..color = Palette.windowSky);
    canvas.save();
    canvas.clipRRect(rr);
    final cx = win.left + ((time * 6) % (win.width * 1.6)) - win.width * 0.3;
    final cloud = Paint()..color = Colors.white;
    canvas.drawCircle(Offset(cx, win.top + win.height * 0.55), win.width * 0.13, cloud);
    canvas.drawCircle(Offset(cx + win.width * 0.14, win.top + win.height * 0.5), win.width * 0.16, cloud);
    canvas.restore();
    final frame = _outline(lw)..color = Palette.outline;
    canvas.drawRRect(rr, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = lw * 2.2
      ..color = Palette.windowFrame);
    canvas.drawRRect(rr.inflate(lw * 1.1), frame);
    canvas.drawLine(Offset(win.center.dx, win.top), Offset(win.center.dx, win.bottom),
        Paint()
          ..color = Palette.windowFrame
          ..strokeWidth = lw * 1.6);
    canvas.drawLine(Offset(win.left, win.center.dy + win.height * 0.08),
        Offset(win.right, win.center.dy + win.height * 0.08),
        Paint()
          ..color = Palette.windowFrame
          ..strokeWidth = lw * 1.6);
    // Sill.
    final sill = RRect.fromRectAndRadius(
        Rect.fromLTWH(win.left - w * 0.02, win.bottom, win.width + w * 0.04, w * 0.025),
        Radius.circular(w * 0.01));
    canvas.drawRRect(sill, Paint()..color = Palette.wallFrame);
    canvas.drawRRect(sill, _outline(lw * 0.7));
  }

  static void _picture(Canvas canvas, HouseGeometry g, double w, double lw) {
    final frame = Rect.fromCenter(
        center: Offset(g.backWall.left + g.backWall.width * 0.7,
            g.backWall.top + g.backWall.height * 0.4),
        width: w * 0.2,
        height: w * 0.15);
    // String.
    final nail = Offset(frame.center.dx, frame.top - w * 0.05);
    final str = _outline(lw * 0.5);
    canvas.drawLine(nail, frame.topLeft + Offset(w * 0.03, 0), str);
    canvas.drawLine(nail, frame.topRight - Offset(w * 0.03, 0), str);
    canvas.drawCircle(nail, lw, Paint()..color = Palette.outline);
    final rr = RRect.fromRectAndRadius(frame, Radius.circular(w * 0.012));
    canvas.drawRRect(rr, Paint()..color = Palette.wood);
    canvas.drawRRect(rr, _outline(lw));
    final art = frame.deflate(w * 0.018);
    canvas.drawRect(art, Paint()..color = Palette.skyBottom);
    // A fish doodle.
    final c = art.center;
    final fw = art.width * 0.5;
    final fish = Path()
      ..moveTo(c.dx - fw * 0.5, c.dy)
      ..quadraticBezierTo(c.dx, c.dy - fw * 0.42, c.dx + fw * 0.4, c.dy)
      ..quadraticBezierTo(c.dx, c.dy + fw * 0.42, c.dx - fw * 0.5, c.dy)
      ..close()
      ..moveTo(c.dx + fw * 0.35, c.dy)
      ..lineTo(c.dx + fw * 0.7, c.dy - fw * 0.25)
      ..lineTo(c.dx + fw * 0.7, c.dy + fw * 0.25)
      ..close();
    canvas.drawPath(fish, Paint()..color = Palette.sofa);
    canvas.drawPath(fish, _outline(lw * 0.6));
    canvas.drawCircle(Offset(c.dx - fw * 0.25, c.dy - fw * 0.05), lw * 0.8,
        Paint()..color = Palette.outline);
  }

  static void _dashed(Canvas c, Offset a, Offset b, Paint p) {
    final d = (b - a).distance;
    final dir = (b - a) / d;
    const dash = 5.0, gap = 5.0;
    var t = 0.0;
    while (t < d) {
      final e = math.min(d, t + dash);
      c.drawLine(a + dir * t, a + dir * e, p);
      t += dash + gap;
    }
  }
}
