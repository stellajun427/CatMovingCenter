import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../game/furniture.dart';

/// Draws the sample furniture with chunky rounded vector shapes.
class FurnitureArt {
  FurnitureArt._();

  static final _fill = Paint()..style = PaintingStyle.fill;
  static final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = StrokeCap.round
    ..color = Palette.outline;

  /// Draws [spec] standing on the floor.
  ///
  /// [footprint] is the screen rect of the floor cells it covers; solid items
  /// stand on its front edge, rugs fill it. [cw] is the width of one cell.
  static void draw(Canvas canvas, FurnitureSpec spec, Rect footprint, double cw,
      {double time = 0}) {
    _line.strokeWidth = math.max(1.6, cw * 0.065);
    final base = Offset(footprint.center.dx, footprint.bottom - footprint.height * 0.25);
    if (!spec.flat) {
      _fill.color = const Color(0x1F000000);
      canvas.drawOval(
          Rect.fromCenter(
              center: base + Offset(0, cw * 0.02),
              width: spec.cols * cw * 0.95,
              height: cw * 0.32),
          _fill);
    }
    final rarity = spec.kind.rarity;
    if (rarity == Rarity.legend) _glow(canvas, spec, base, footprint, cw);
    final filter = _rarityFilter(rarity);
    if (filter != null) {
      final top = base.dy - (spec.height + 0.8) * cw;
      canvas.saveLayer(
          Rect.fromLTRB(footprint.left - cw, top, footprint.right + cw, footprint.bottom + cw),
          Paint()..colorFilter = filter);
    }
    _drawShape(canvas, spec, base, footprint, cw, time);
    if (filter != null) canvas.restore();
    if (rarity == Rarity.rare || rarity == Rarity.legend) {
      _sparkles(canvas, spec, base, footprint, cw, time, rarity == Rarity.legend);
    }
  }

  static void _drawShape(
      Canvas canvas, FurnitureSpec spec, Offset base, Rect footprint, double cw, double time) {
    switch (spec.kind.base) {
      case FurnitureKind.rug:
        _rug(canvas, footprint, cw);
        break;
      case FurnitureKind.cushion:
        _cushion(canvas, base, cw);
        break;
      case FurnitureKind.sofa:
        _sofa(canvas, base, cw);
        break;
      case FurnitureKind.plant:
        _plant(canvas, base, cw, time);
        break;
      case FurnitureKind.bookshelf:
        _bookshelf(canvas, base, cw);
        break;
      case FurnitureKind.catTower:
        _catTower(canvas, base, cw, time);
        break;
      case FurnitureKind.lamp:
        _lamp(canvas, base, cw, time);
        break;
      case FurnitureKind.catHouse:
        _catHouse(canvas, base, cw);
        break;
      default:
        break;
    }
  }

  // ------------------------------------------------------------ rarity

  /// 고급 and 희귀 pieces come in another colourway; 전설 pieces are gold.
  static ColorFilter? _rarityFilter(Rarity r) => switch (r) {
        Rarity.common => null,
        Rarity.fine => _hue(130),
        Rarity.rare => _hue(235),
        Rarity.legend => _gold,
      };

  /// Gold: keeps how light each colour is and turns it gold. It works on
  /// colour only, so see-through pixels stay see-through.
  static final _gold = () {
    const lr = 0.2126, lg = 0.7152, lb = 0.0722;
    List<double> row(double k, double add) => [k * lr, k * lg, k * lb, 0, add * 255];
    return ColorFilter.matrix(<double>[
      ...row(0.65, 0.35),
      ...row(0.65, 0.20),
      ...row(0.40, 0.00),
      0, 0, 0, 1, 0,
    ]);
  }();

  static final _hues = <int, ColorFilter>{};

  /// Turns every colour around the colour wheel by [deg], keeping how light
  /// it is, so a piece keeps its shading in new colours.
  static ColorFilter _hue(int deg) => _hues[deg] ??= () {
        final a = deg * math.pi / 180;
        final c = math.cos(a);
        final s = math.sin(a);
        return ColorFilter.matrix(<double>[
          0.213 + c * 0.787 - s * 0.213, 0.715 - c * 0.715 - s * 0.715, 0.072 - c * 0.072 + s * 0.928, 0, 0,
          0.213 - c * 0.213 + s * 0.143, 0.715 + c * 0.285 + s * 0.140, 0.072 - c * 0.072 - s * 0.283, 0, 0,
          0.213 - c * 0.213 - s * 0.787, 0.715 - c * 0.715 + s * 0.715, 0.072 + c * 0.928 + s * 0.072, 0, 0,
          0, 0, 0, 1, 0,
        ]);
      }();

  static void _glow(Canvas c, FurnitureSpec spec, Offset base, Rect fp, double cw) {
    final h = spec.flat ? fp.height : spec.height * cw;
    final centre = spec.flat ? fp.center : base - Offset(0, h / 2);
    final r = math.max(spec.cols * cw, h) * 0.75;
    c.drawCircle(
        centre,
        r,
        Paint()
          ..shader = const RadialGradient(colors: [Color(0x88FFE27A), Color(0x00FFE27A)])
              .createShader(Rect.fromCircle(center: centre, radius: r)));
  }

  static void _sparkles(Canvas c, FurnitureSpec spec, Offset base, Rect fp, double cw,
      double time, bool gold) {
    final h = spec.flat ? fp.height : spec.height * cw;
    final top = spec.flat ? fp.top : base.dy - h;
    final w = spec.cols * cw;
    final spots = [
      Offset(base.dx - w * 0.42, top + h * 0.22),
      Offset(base.dx + w * 0.4, top + h * 0.05),
      Offset(base.dx + w * 0.18, top + h * 0.62),
    ];
    final fill = Paint()..color = gold ? const Color(0xFFFFF4B0) : Colors.white;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = math.max(1.0, cw * 0.035)
      ..color = gold ? const Color(0xFFE5892A) : const Color(0xFF4F8FDB);
    for (var i = 0; i < spots.length; i++) {
      final pulse = 0.75 + 0.25 * math.sin(time * 3 + i * 2.1);
      final s = cw * (gold ? 0.17 : 0.13) * pulse;
      final o = spots[i];
      final star = Path()
        ..moveTo(o.dx, o.dy - s)
        ..quadraticBezierTo(o.dx, o.dy, o.dx + s, o.dy)
        ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy + s)
        ..quadraticBezierTo(o.dx, o.dy, o.dx - s, o.dy)
        ..quadraticBezierTo(o.dx, o.dy, o.dx, o.dy - s)
        ..close();
      c.drawPath(star, fill);
      c.drawPath(star, edge);
    }
  }

  /// Draws [spec] centred in [box] (for inventory thumbnails).
  static void drawThumbnail(Canvas canvas, FurnitureSpec spec, Rect box) {
    final h = spec.flat ? spec.rows * 0.55 : spec.height + 0.4;
    final cw = math.min(box.width / (spec.cols + 0.3), box.height / h);
    final fpH = spec.flat ? spec.rows * cw * 0.55 : cw * 0.5;
    final bottom = spec.flat
        ? box.center.dy + fpH / 2
        : box.center.dy + spec.height * cw / 2 + fpH * 0.25;
    final fp = Rect.fromLTWH(
        box.center.dx - spec.cols * cw / 2, bottom - fpH, spec.cols * cw, fpH);
    draw(canvas, spec, fp, cw);
  }

  static void _shape(Canvas c, RRect r, Color color) {
    _fill.color = color;
    c.drawRRect(r, _fill);
    c.drawRRect(r, _line);
  }

  static void _path(Canvas c, Path p, Color color) {
    _fill.color = color;
    c.drawPath(p, _fill);
    c.drawPath(p, _line);
  }

  static RRect _rr(double l, double t, double w, double h, double r) =>
      RRect.fromRectAndRadius(Rect.fromLTWH(l, t, w, h), Radius.circular(r));

  // ------------------------------------------------------------------ rug
  static void _rug(Canvas c, Rect fp, double cw) {
    final r = fp.deflate(cw * 0.08);
    // Tassels.
    final tassel = Paint()
      ..color = Palette.rugDark
      ..strokeWidth = math.max(1.2, cw * 0.045)
      ..strokeCap = StrokeCap.round;
    for (var y = r.top + cw * 0.15; y < r.bottom - cw * 0.05; y += cw * 0.16) {
      c.drawLine(Offset(r.left, y), Offset(r.left - cw * 0.12, y), tassel);
      c.drawLine(Offset(r.right, y), Offset(r.right + cw * 0.12, y), tassel);
    }
    _shape(c, RRect.fromRectAndRadius(r, Radius.circular(cw * 0.3)), Palette.rug);
    final inner = r.deflate(cw * 0.2);
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..color = Colors.white.withValues(alpha: 0.75)
      ..strokeWidth = math.max(1.2, cw * 0.05);
    c.drawRRect(RRect.fromRectAndRadius(inner, Radius.circular(cw * 0.2)), dash);
    // Little paw prints in the middle.
    final paw = Paint()..color = Palette.rugDark;
    final centre = inner.center;
    for (final o in [Offset(-cw * 0.45, cw * 0.05), Offset(cw * 0.45, -cw * 0.05)]) {
      final p = centre + o;
      c.drawOval(Rect.fromCenter(center: p, width: cw * 0.26, height: cw * 0.2), paw);
      for (final t in [-1.0, 0.0, 1.0]) {
        c.drawCircle(p + Offset(t * cw * 0.12, -cw * 0.15 - (t == 0 ? cw * 0.03 : 0)),
            cw * 0.05, paw);
      }
    }
  }

  // -------------------------------------------------------------- cushion
  static void _cushion(Canvas c, Offset b, double cw) {
    final w = cw * 1.7, h = cw * 0.55;
    final body = Path()
      ..moveTo(b.dx - w / 2, b.dy - h * 0.35)
      ..quadraticBezierTo(b.dx - w / 2 - cw * 0.06, b.dy - h, b.dx - w * 0.2, b.dy - h * 0.95)
      ..quadraticBezierTo(b.dx, b.dy - h * 1.15, b.dx + w * 0.2, b.dy - h * 0.95)
      ..quadraticBezierTo(b.dx + w / 2 + cw * 0.06, b.dy - h, b.dx + w / 2, b.dy - h * 0.35)
      ..quadraticBezierTo(b.dx + w / 2, b.dy, b.dx, b.dy)
      ..quadraticBezierTo(b.dx - w / 2, b.dy, b.dx - w / 2, b.dy - h * 0.35)
      ..close();
    _path(c, body, Palette.cushion);
    _fill.color = Palette.cushionDark;
    c.drawOval(
        Rect.fromCenter(center: Offset(b.dx, b.dy - h * 0.25), width: w * 0.7, height: h * 0.3),
        _fill);
    _fill.color = Colors.white.withValues(alpha: 0.6);
    c.drawOval(
        Rect.fromCenter(center: Offset(b.dx - w * 0.22, b.dy - h * 0.75), width: w * 0.22, height: h * 0.16),
        _fill);
    _fill.color = Palette.cushionDark;
    c.drawCircle(Offset(b.dx, b.dy - h * 0.55), cw * 0.07, _fill);
  }

  // ----------------------------------------------------------------- sofa
  static void _sofa(Canvas c, Offset b, double cw) {
    final w = cw * 2.8, h = cw * 1.7;
    final l = b.dx - w / 2;
    // Legs.
    for (final x in [l + cw * 0.3, l + w - cw * 0.3]) {
      _shape(c, _rr(x - cw * 0.07, b.dy - cw * 0.2, cw * 0.14, cw * 0.2, cw * 0.05), Palette.woodDark);
    }
    // Back rest.
    _shape(c, _rr(l + cw * 0.2, b.dy - h, w - cw * 0.4, h * 0.62, cw * 0.32), Palette.sofa);
    // Seat.
    _shape(c, _rr(l + cw * 0.15, b.dy - h * 0.5, w - cw * 0.3, h * 0.38, cw * 0.2), Palette.sofaDark);
    // Seat cushions split.
    _line.strokeWidth *= 0.8;
    c.drawLine(Offset(b.dx, b.dy - h * 0.48), Offset(b.dx, b.dy - h * 0.15), _line);
    _line.strokeWidth /= 0.8;
    // Arms.
    for (final x in [l, l + w - cw * 0.42]) {
      _shape(c, _rr(x, b.dy - h * 0.72, cw * 0.42, h * 0.6, cw * 0.2), Palette.sofa);
    }
    _fill.color = Colors.white.withValues(alpha: 0.5);
    c.drawRRect(_rr(l + cw * 0.5, b.dy - h * 0.9, cw * 0.6, cw * 0.1, cw * 0.05), _fill);
  }

  // ---------------------------------------------------------------- plant
  static void _plant(Canvas c, Offset b, double cw, double time) {
    final potW = cw * 0.72, potH = cw * 0.62;
    final sway = math.sin(time * 1.3) * 0.04;
    // Leaves.
    c.save();
    c.translate(b.dx, b.dy - potH);
    c.rotate(sway);
    final leaves = [
      (-0.75, 0.95, -0.9),
      (0.7, 0.9, 0.85),
      (-0.3, 1.35, -0.35),
      (0.3, 1.3, 0.4),
      (0.0, 1.55, 0.0),
    ];
    for (final (dx, up, rot) in leaves) {
      final p = Offset(dx * cw * 0.5, -up * cw * 0.75);
      final stem = Paint()
        ..color = Palette.plantLeafDark
        ..strokeWidth = math.max(1.4, cw * 0.06)
        ..strokeCap = StrokeCap.round;
      c.drawLine(Offset.zero, p, stem);
      c.save();
      c.translate(p.dx, p.dy);
      c.rotate(rot);
      final leaf = Path()
        ..moveTo(0, cw * 0.32)
        ..quadraticBezierTo(-cw * 0.5, cw * 0.05, -cw * 0.08, -cw * 0.42)
        ..lineTo(0, -cw * 0.3)
        ..lineTo(cw * 0.08, -cw * 0.42)
        ..quadraticBezierTo(cw * 0.5, cw * 0.05, 0, cw * 0.32)
        ..close();
      _path(c, leaf, Palette.plantLeaf);
      final vein = Paint()
        ..color = Palette.plantLeafDark
        ..strokeWidth = math.max(1, cw * 0.035)
        ..strokeCap = StrokeCap.round;
      c.drawLine(Offset(0, cw * 0.25), Offset(0, -cw * 0.25), vein);
      // Monstera notches.
      c.drawLine(Offset(-cw * 0.06, -cw * 0.02), Offset(-cw * 0.26, -cw * 0.08), vein);
      c.drawLine(Offset(cw * 0.06, cw * 0.06), Offset(cw * 0.26, cw * 0.0), vein);
      c.restore();
    }
    c.restore();
    // Pot.
    final pot = Path()
      ..moveTo(b.dx - potW / 2, b.dy - potH)
      ..lineTo(b.dx + potW / 2, b.dy - potH)
      ..lineTo(b.dx + potW * 0.38, b.dy)
      ..lineTo(b.dx - potW * 0.38, b.dy)
      ..close();
    _path(c, pot, Palette.pot);
    _shape(c, _rr(b.dx - potW * 0.58, b.dy - potH - cw * 0.12, potW * 1.16, cw * 0.2, cw * 0.08),
        Palette.pot);
  }

  // ------------------------------------------------------------ bookshelf
  static void _bookshelf(Canvas c, Offset b, double cw) {
    final w = cw * 1.8, h = cw * 2.2;
    final l = b.dx - w / 2, t = b.dy - h;
    _shape(c, _rr(l, t, w, h, cw * 0.12), Palette.wood);
    final inner = cw * 0.12;
    final shelfH = (h - inner * 3) / 2;
    final colors = [Palette.book1, Palette.book2, Palette.book3, Palette.sofa, Palette.cushion];
    for (var s = 0; s < 2; s++) {
      final top = t + inner + s * (shelfH + inner);
      _shape(c, _rr(l + inner, top, w - inner * 2, shelfH, cw * 0.06), Palette.woodDark);
      // Books.
      var x = l + inner * 1.6;
      var i = s * 2;
      final end = l + w - inner * 1.6;
      while (x < end - cw * 0.16) {
        final bw = cw * (0.17 + (i % 3) * 0.04);
        final bh = shelfH * (0.68 + (i % 2) * 0.18);
        final lean = s == 1 && i % 5 == 4;
        c.save();
        if (lean) {
          c.translate(x, top + shelfH);
          c.rotate(0.25);
          c.translate(-x, -(top + shelfH));
        }
        _shape(c, _rr(x, top + shelfH - bh, bw, bh, cw * 0.04), colors[i % colors.length]);
        c.restore();
        x += bw + cw * 0.04;
        i++;
        if (s == 0 && x > l + w * 0.62) break; // leave room for a fishbowl
      }
      if (s == 0) {
        // A tiny fish bowl.
        final bowl = Offset(l + w * 0.8, top + shelfH - cw * 0.2);
        _fill.color = Palette.windowSky;
        c.drawCircle(bowl, cw * 0.2, _fill);
        c.drawCircle(bowl, cw * 0.2, _line);
        _fill.color = Palette.catStripe;
        c.drawOval(Rect.fromCenter(center: bowl + Offset(0, cw * 0.04), width: cw * 0.14, height: cw * 0.08), _fill);
      }
    }
  }

  // ------------------------------------------------------------ cat tower
  static void _catTower(Canvas c, Offset b, double cw, double time) {
    final w = cw * 1.9;
    // Base.
    _shape(c, _rr(b.dx - w / 2, b.dy - cw * 0.32, w, cw * 0.32, cw * 0.14), Palette.wood);
    // Poles (sisal).
    void pole(double x, double bottom, double top) {
      final r = _rr(x - cw * 0.14, top, cw * 0.28, bottom - top, cw * 0.06);
      _shape(c, r, Palette.sisal);
      final rope = Paint()
        ..color = Palette.woodDark.withValues(alpha: 0.5)
        ..strokeWidth = math.max(1, cw * 0.03);
      for (var y = top + cw * 0.1; y < bottom - cw * 0.05; y += cw * 0.11) {
        c.drawLine(Offset(x - cw * 0.12, y), Offset(x + cw * 0.12, y + cw * 0.03), rope);
      }
    }

    pole(b.dx - w * 0.28, b.dy - cw * 0.3, b.dy - cw * 1.4);
    pole(b.dx + w * 0.22, b.dy - cw * 0.3, b.dy - cw * 2.38);
    // Middle platform.
    _shape(c, _rr(b.dx - w * 0.5, b.dy - cw * 1.5, w * 0.62, cw * 0.22, cw * 0.1), Palette.towerCarpet);
    // Hanging toy.
    final swing = math.sin(time * 2.2) * 0.25;
    final hook = Offset(b.dx - w * 0.3, b.dy - cw * 1.3);
    final toy = hook + Offset(math.sin(swing) * cw * 0.45, math.cos(swing) * cw * 0.45);
    final string = Paint()
      ..color = Palette.outline
      ..strokeWidth = math.max(1, cw * 0.025);
    c.drawLine(hook, toy, string);
    _fill.color = Palette.cushion;
    c.drawCircle(toy, cw * 0.1, _fill);
    c.drawCircle(toy, cw * 0.1, _line);
    // Top bed (bowl).
    final top = b.dy - cw * 2.5;
    _shape(c, _rr(b.dx - w * 0.5, top - cw * 0.02, w, cw * 0.28, cw * 0.14), Palette.towerCarpet);
    final rim = Path()
      ..moveTo(b.dx - w * 0.5, top)
      ..quadraticBezierTo(b.dx - w * 0.52, top - cw * 0.35, b.dx - w * 0.36, top - cw * 0.3)
      ..lineTo(b.dx - w * 0.36, top)
      ..close();
    _path(c, rim, Palette.towerCarpet);
    final rim2 = Path()
      ..moveTo(b.dx + w * 0.5, top)
      ..quadraticBezierTo(b.dx + w * 0.52, top - cw * 0.35, b.dx + w * 0.36, top - cw * 0.3)
      ..lineTo(b.dx + w * 0.36, top)
      ..close();
    _path(c, rim2, Palette.towerCarpet);
  }

  // ----------------------------------------------------------------- lamp
  static void _lamp(Canvas c, Offset b, double cw, double time) {
    final glow = 0.5 + math.sin(time * 1.5) * 0.08;
    // Soft light pool on the floor.
    _fill.color = Palette.yellow.withValues(alpha: 0.18 * glow * 2);
    c.drawOval(
        Rect.fromCenter(center: b, width: cw * 1.4, height: cw * 0.42), _fill);
    // Base and pole.
    _shape(c, _rr(b.dx - cw * 0.3, b.dy - cw * 0.16, cw * 0.6, cw * 0.16, cw * 0.08),
        Palette.woodDark);
    _shape(c, _rr(b.dx - cw * 0.05, b.dy - cw * 2.0, cw * 0.1, cw * 1.86, cw * 0.05),
        Palette.wood);
    // Shade: a round dome.
    final top = b.dy - cw * 2.5;
    final shade = Path()
      ..moveTo(b.dx - cw * 0.46, top + cw * 0.58)
      ..quadraticBezierTo(b.dx - cw * 0.44, top, b.dx, top)
      ..quadraticBezierTo(b.dx + cw * 0.44, top, b.dx + cw * 0.46, top + cw * 0.58)
      ..close();
    // Glow under the shade.
    _fill.color = Palette.yellow.withValues(alpha: 0.35 * glow);
    c.drawCircle(Offset(b.dx, top + cw * 0.62), cw * 0.42, _fill);
    _path(c, shade, const Color(0xFFFFE7A3));
    // A little moon on the shade.
    final moon = Offset(b.dx + cw * 0.06, top + cw * 0.3);
    _fill.color = Palette.yellow;
    c.drawCircle(moon, cw * 0.12, _fill);
    _fill.color = const Color(0xFFFFE7A3);
    c.drawCircle(moon + Offset(cw * 0.06, -cw * 0.03), cw * 0.1, _fill);
  }

  // ------------------------------------------------------------ cat house
  static void _catHouse(Canvas c, Offset b, double cw) {
    final w = cw * 1.8, h = cw * 1.25;
    final l = b.dx - w / 2;
    final wallTop = b.dy - h;
    // Walls.
    _shape(c, _rr(l, wallTop, w, h, cw * 0.14), Palette.wood);
    // Plank lines.
    final plank = Paint()
      ..color = Palette.woodDark.withValues(alpha: 0.6)
      ..strokeWidth = math.max(1, cw * 0.03);
    for (var y = wallTop + h * 0.3; y < b.dy - cw * 0.1; y += h * 0.26) {
      c.drawLine(Offset(l + cw * 0.08, y), Offset(l + w - cw * 0.08, y), plank);
    }
    // Round door.
    final door = Rect.fromCenter(
        center: Offset(b.dx, b.dy - h * 0.38), width: w * 0.44, height: h * 0.62);
    _fill.color = const Color(0xFF6B4A3A);
    c.drawOval(door, _fill);
    c.drawOval(door, _line);
    // Two shining eyes in the dark doorway.
    _fill.color = Palette.yellow;
    for (final dx in [-0.08, 0.08]) {
      c.drawOval(
          Rect.fromCenter(
              center: Offset(b.dx + dx * w, door.center.dy - door.height * 0.08),
              width: cw * 0.07,
              height: cw * 0.1),
          _fill);
    }
    // Roof.
    final roofTop = b.dy - cw * 1.95;
    final roof = Path()
      ..moveTo(l - cw * 0.16, wallTop + cw * 0.12)
      ..lineTo(b.dx - w * 0.22, roofTop)
      ..lineTo(b.dx + w * 0.22, roofTop)
      ..lineTo(l + w + cw * 0.16, wallTop + cw * 0.12)
      ..close();
    _path(c, roof, Palette.roof);
    // Cushion on the flat roof top.
    _shape(c, _rr(b.dx - w * 0.24, roofTop - cw * 0.12, w * 0.48, cw * 0.18, cw * 0.09),
        Palette.cushion);
    // Paw sign above the door.
    final paw = Paint()..color = Palette.roofDark;
    final pc = Offset(b.dx, wallTop + h * 0.2);
    c.drawOval(Rect.fromCenter(center: pc, width: cw * 0.2, height: cw * 0.15), paw);
    for (final t in [-1.0, 0.0, 1.0]) {
      c.drawCircle(pc + Offset(t * cw * 0.09, -cw * 0.11 - (t == 0 ? cw * 0.02 : 0)),
          cw * 0.04, paw);
    }
  }
}
