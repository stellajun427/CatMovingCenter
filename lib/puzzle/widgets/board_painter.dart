import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/palette.dart';
import '../../game/furniture.dart';
import '../../painters/furniture_art.dart';
import '../controllers/puzzle_controller.dart';
import '../models/board.dart';

/// Colours of the six kinds of block, each with its own little picture.
class BlockColors {
  BlockColors._();
  static const fill = [
    Color(0xFFFF8E8E), // yarn ball
    Color(0xFF8CC8F5), // fish
    Color(0xFFFFD45C), // paw
    Color(0xFF8BD48F), // catnip leaf
    Color(0xFFC3A6F0), // bell
    Color(0xFFFFB3D1), // heart
  ];
  static const dark = [
    Color(0xFFE56868),
    Color(0xFF5FA6DB),
    Color(0xFFE9A93A),
    Color(0xFF5DB466),
    Color(0xFF9A7BD6),
    Color(0xFFEB86AE),
  ];

  /// The little picture on each block: a deeper shade of the block's own
  /// colour, so neighbouring colours stay easy to tell apart.
  static const mark = [
    Color(0xFFC94848),
    Color(0xFF3A82BD),
    Color(0xFFC4861C),
    Color(0xFF3C9446),
    Color(0xFF7655BE),
    Color(0xFFD45C8C),
  ];

  /// Wooden box blocks.
  static const wood = Color(0xFFD9A066);
  static const woodDark = Color(0xFFA8713F);
  static const woodLight = Color(0xFFEBC08C);

  static Color fillOf(int color) => color < 0 ? wood : fill[color % 6];
}

/// Where the board sits on screen, and cell <-> pixel conversion.
class BoardLayout {
  BoardLayout(Size size)
      : cell = math.min(size.width / PuzzleController.cols,
            size.height / PuzzleController.rows) {
    final w = cell * PuzzleController.cols;
    final h = cell * PuzzleController.rows;
    rect = Rect.fromLTWH((size.width - w) / 2, (size.height - h) / 2, w, h);
  }

  final double cell;
  late final Rect rect;

  Offset topLeft(double row, double col) =>
      Offset(rect.left + col * cell, rect.top + row * cell);

  Cell? cellAt(Offset p) {
    if (!rect.contains(p)) return null;
    final c = ((p.dx - rect.left) / cell).floor();
    final r = ((p.dy - rect.top) / cell).floor();
    return (
      r.clamp(0, PuzzleController.rows - 1),
      c.clamp(0, PuzzleController.cols - 1),
    );
  }
}

class BoardPainter extends CustomPainter {
  BoardPainter(this.c) : super(repaint: c);

  final PuzzleController c;

  static final _fill = Paint()..style = PaintingStyle.fill;
  static final _line = Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  @override
  void paint(Canvas canvas, Size size) {
    final l = BoardLayout(size);
    final b = c.board;
    final cell = l.cell;

    // Board tray.
    final tray = RRect.fromRectAndRadius(l.rect.inflate(6), Radius.circular(cell * 0.3));
    _fill.color = const Color(0xFFFFF3E0);
    canvas.drawRRect(tray, _fill);
    for (var r = 0; r < b.rows; r++) {
      for (var col = 0; col < b.cols; col++) {
        final rect = Rect.fromLTWH(l.rect.left + col * cell, l.rect.top + r * cell, cell, cell);
        if (b.isHole(r, col)) {
          _drawHole(canvas, rect);
          continue;
        }
        if ((r + col).isEven) continue;
        _fill.color = const Color(0xFFFBE6C8);
        canvas.drawRect(rect, _fill);
      }
    }

    canvas.save();
    canvas.clipRRect(RRect.fromRectAndRadius(l.rect, Radius.circular(cell * 0.25)));

    // The bottom row: blocks here are carried away with the furniture.
    _fill.color = const Color(0x1AFF7A3A);
    canvas.drawRect(Rect.fromLTWH(l.rect.left, l.rect.top + (b.rows - 1) * cell, l.rect.width, cell), _fill);

    // Hint glow.
    final hint = c.hint;
    if (hint != null) {
      final pulse = 0.5 + 0.5 * math.sin(c.time * 6);
      for (final (r, col) in [hint.$1, hint.$2]) {
        _fill.color = Colors.white.withValues(alpha: 0.35 + 0.35 * pulse);
        canvas.drawRRect(
            RRect.fromRectAndRadius(
                Rect.fromLTWH(l.rect.left + col * cell, l.rect.top + r * cell, cell, cell).deflate(1),
                Radius.circular(cell * 0.25)),
            _fill);
      }
    }

    // Blocks.
    for (final (t, r, col) in b.allTiles) {
      final o = c.offsets[t.id] ?? (0.0, 0.0);
      final rect = Rect.fromLTWH(
          l.rect.left + (col + o.$2) * cell, l.rect.top + (r + o.$1) * cell, cell, cell);
      final sel = c.selected == (r, col);
      _drawBlock(canvas, rect.deflate(cell * (sel ? 0.02 : 0.06)), t.color, t.special, sel);
    }

    // Boxes: cages fixed to their cells, over the block inside.
    for (final (r, col, hp) in b.cages) {
      final shake = c.boxShake[r * b.cols + col] ?? 0;
      final dx = math.sin(shake * 60) * cell * 0.06 * (shake / 0.3);
      final rect = Rect.fromLTWH(l.rect.left + col * cell, l.rect.top + r * cell, cell, cell);
      _drawBox(canvas, rect.shift(Offset(dx, 0)).deflate(cell * 0.03), hp);
    }

    // Furniture.
    for (final p in b.pieces) {
      final o = c.offsets[p.id] ?? (0.0, 0.0);
      final rect = Rect.fromLTWH(l.rect.left + p.col * cell,
          l.rect.top + (p.row + o.$1) * cell, p.w * cell, p.h * cell);
      _drawPiece(canvas, rect.deflate(cell * 0.05), p.kind, cell, junk: p.junk);
    }

    // Pops.
    for (final p in c.pops) {
      final k = (p.t / 0.35).clamp(0.0, 1.0);
      final center = l.topLeft(p.row + 0.5, p.col + 0.5);
      _fill.color = (p.crushed ? const Color(0xFFB9A48C) : BlockColors.fillOf(p.color))
          .withValues(alpha: 1 - k);
      canvas.drawCircle(center, cell * 0.4 * (1 - k * 0.6), _fill);
      if (!p.crushed) {
        _fill.color = Colors.white.withValues(alpha: 1 - k);
        for (var i = 0; i < 5; i++) {
          final a = i / 5 * math.pi * 2 + p.row;
          canvas.drawCircle(center + Offset(math.cos(a), math.sin(a)) * cell * (0.2 + 0.4 * k),
              cell * 0.06 * (1 - k), _fill);
        }
      }
    }

    // Line and bomb flashes.
    for (final x in c.blasts) {
      final k = (x.t / 0.4).clamp(0.0, 1.0);
      _fill.color = Colors.white.withValues(alpha: 0.75 * (1 - k));
      switch (x.special) {
        case Special.lineH:
          canvas.drawRect(Rect.fromLTWH(l.rect.left, l.rect.top + (x.row + 0.5 - 0.3 * (1 - k)) * cell,
              l.rect.width, cell * 0.6 * (1 - k)), _fill);
        case Special.lineV:
          canvas.drawRect(Rect.fromLTWH(l.rect.left + (x.col + 0.5 - 0.3 * (1 - k)) * cell, l.rect.top,
              cell * 0.6 * (1 - k), l.rect.height), _fill);
        case Special.bomb:
          canvas.drawCircle(l.topLeft(x.row + 0.5, x.col + 0.5), cell * (0.6 + 1.2 * k), _fill);
        case Special.colorBomb:
          // A ring that sweeps over the whole board.
          final ring = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = cell * 0.5 * (1 - k)
            ..color = Colors.white.withValues(alpha: 0.8 * (1 - k));
          canvas.drawCircle(l.topLeft(x.row + 0.5, x.col + 0.5), cell * (0.5 + 8 * k), ring);
        case Special.none:
          break;
      }
    }
    canvas.restore();

    _drawGuide(canvas, l, b.rows);

    // Furniture lifted off: rises and fades.
    for (final f in c.lifts) {
      final k = Curves.easeOut.transform((f.t / 1.0).clamp(0.0, 1.0));
      final rect = Rect.fromLTWH(l.rect.left + f.col * cell,
          l.rect.top + (f.row - k * 1.6) * cell, f.w * cell, f.h * cell);
      canvas.saveLayer(null, Paint()..color = Colors.white.withValues(alpha: 1 - k * 0.9));
      final s = 1 + 0.15 * math.sin(k * math.pi);
      canvas.translate(rect.center.dx, rect.center.dy);
      canvas.scale(s);
      canvas.translate(-rect.center.dx, -rect.center.dy);
      _drawPiece(canvas, rect.deflate(cell * 0.05), f.kind, cell, glow: f.junk == null, junk: f.junk);
      canvas.restore();
    }

    for (final f in c.floats) {
      final k = (f.t / 1.1).clamp(0.0, 1.0);
      final pos = l.topLeft(f.row - k * 0.8, f.col);
      _text(canvas, f.text, pos, cell * 0.36, 1 - math.max(0, k - 0.6) / 0.4);
    }
  }

  /// Red-to-orange dashed line one row above the bottom: furniture that
  /// reaches it is collected.
  void _drawGuide(Canvas canvas, BoardLayout l, int rows) {
    final y = l.rect.top + (rows - 1) * l.cell;
    final dash = l.cell * 0.28;
    final gap = l.cell * 0.16;
    final paint = Paint()
      ..strokeWidth = math.max(3, l.cell * 0.07)
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    final shift = (c.time * l.cell * 0.6) % (dash + gap);
    for (var x = l.rect.left - dash + shift; x < l.rect.right; x += dash + gap) {
      final x0 = math.max(x, l.rect.left);
      final x1 = math.min(x + dash, l.rect.right);
      if (x1 <= x0) continue;
      final t = ((x0 - l.rect.left) / l.rect.width).clamp(0.0, 1.0);
      paint.color = Color.lerp(const Color(0xFFFF4F4F), const Color(0xFFFF9F2E), t)!;
      canvas.drawLine(Offset(x0, y), Offset(x1, y), paint);
    }
  }

  void _drawBlock(Canvas canvas, Rect r, int color, Special special, bool selected) {
    final i = color % 6;
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.28));
    _fill.color = BlockColors.dark[i];
    canvas.drawRRect(rr.shift(Offset(0, r.height * 0.06)), _fill);
    _fill.color = BlockColors.fill[i];
    canvas.drawRRect(rr, _fill);
    _fill.color = Colors.white.withValues(alpha: 0.35);
    canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromLTWH(r.left + r.width * 0.14, r.top + r.height * 0.08, r.width * 0.72, r.height * 0.22),
            Radius.circular(r.width * 0.12)),
        _fill);
    _line
      ..color = selected ? Colors.white : Palette.outline
      ..strokeWidth = math.max(1.5, r.width * (selected ? 0.08 : 0.045));
    canvas.drawRRect(rr, _line);

    _drawGlyph(canvas, r.center, r.width * 0.22, i);

    switch (special) {
      case Special.lineH:
        _stripes(canvas, r, true);
      case Special.lineV:
        _stripes(canvas, r, false);
      case Special.bomb:
        _line
          ..color = Colors.white
          ..strokeWidth = r.width * 0.07;
        canvas.drawCircle(r.center, r.width * 0.42, _line);
        _fill.color = Colors.white;
        for (var k = 0; k < 4; k++) {
          final a = k * math.pi / 2 + math.pi / 4;
          canvas.drawCircle(r.center + Offset(math.cos(a), math.sin(a)) * r.width * 0.42, r.width * 0.06, _fill);
        }
      case Special.colorBomb:
        // A white inner frame and a sparkle in each corner.
        _line
          ..color = Colors.white
          ..strokeWidth = r.width * 0.06;
        canvas.drawRRect(
            RRect.fromRectAndRadius(r.deflate(r.width * 0.12), Radius.circular(r.width * 0.2)), _line);
        _fill.color = Colors.white;
        for (final (fx, fy) in [(0.2, 0.2), (0.8, 0.2), (0.2, 0.8), (0.8, 0.8)]) {
          _sparkle(canvas, Offset(r.left + r.width * fx, r.top + r.height * fy), r.width * 0.11);
        }
      case Special.none:
        break;
    }
  }

  void _sparkle(Canvas canvas, Offset c, double s) {
    canvas.drawPath(
        Path()
          ..moveTo(c.dx, c.dy - s)
          ..quadraticBezierTo(c.dx, c.dy, c.dx + s, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + s)
          ..quadraticBezierTo(c.dx, c.dy, c.dx - s, c.dy)
          ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - s)
          ..close(),
        _fill);
  }

  /// A cell cut out of the board: a sunken, striped patch with no block.
  void _drawHole(Canvas canvas, Rect r) {
    _fill.color = const Color(0xFFE2C9A6);
    canvas.drawRect(r, _fill);
    canvas.save();
    canvas.clipRect(r);
    _line
      ..color = const Color(0xFFD4B892)
      ..strokeWidth = r.width * 0.08;
    for (var k = -1.0; k <= 1.0; k += 0.34) {
      canvas.drawLine(Offset(r.left + r.width * k, r.bottom), Offset(r.left + r.width * (k + 1), r.top), _line);
    }
    canvas.restore();
  }

  /// A wooden crate holding the block on its cell: a frame with slats, so
  /// the block shows through. A box that needs two hits has a second, darker
  /// frame of planks and metal corners; after its first hit it looks like a
  /// one-hit box.
  void _drawBox(Canvas canvas, Rect r, int hp) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(r.width * 0.14));
    final w = r.width;
    // Slats over the block.
    _line
      ..color = BlockColors.wood
      ..strokeWidth = w * 0.11;
    for (final k in [0.36, 0.64]) {
      canvas.drawLine(Offset(r.left + w * k, r.top + w * 0.1), Offset(r.left + w * k, r.bottom - w * 0.1), _line);
    }
    _line
      ..color = BlockColors.woodDark
      ..strokeWidth = math.max(1, w * 0.025);
    for (final k in [0.36, 0.64]) {
      canvas.drawLine(Offset(r.left + w * (k - 0.055), r.top + w * 0.1),
          Offset(r.left + w * (k - 0.055), r.bottom - w * 0.1), _line);
    }
    // Frame.
    final frame = rr.deflate(w * 0.06);
    _line
      ..color = hp >= 2 ? BlockColors.woodDark : BlockColors.wood
      ..strokeWidth = w * (hp >= 2 ? 0.2 : 0.13);
    canvas.drawRRect(frame, _line);
    _line
      ..color = BlockColors.woodLight
      ..strokeWidth = math.max(1, w * 0.03);
    canvas.drawRRect(frame.deflate(w * (hp >= 2 ? 0.07 : 0.04)), _line);
    if (hp >= 2) {
      // A second frame of planks with nails, and metal corners.
      _line
        ..color = BlockColors.wood
        ..strokeWidth = w * 0.07;
      canvas.drawRRect(rr.deflate(w * 0.17), _line);
      _fill.color = const Color(0xFF9AA4AE);
      final s = w * 0.24;
      for (final p in [r.topLeft, r.topRight - Offset(s, 0), r.bottomLeft - Offset(0, s), r.bottomRight - Offset(s, s)]) {
        canvas.drawRRect(
            RRect.fromRectAndRadius(Rect.fromLTWH(p.dx, p.dy, s, s), Radius.circular(s * 0.3)), _fill);
      }
      _fill.color = const Color(0xFF6E7781);
      for (final p in [
        r.topLeft + Offset(s / 2, s / 2),
        r.topRight + Offset(-s / 2, s / 2),
        r.bottomLeft + Offset(s / 2, -s / 2),
        r.bottomRight + Offset(-s / 2, -s / 2),
      ]) {
        canvas.drawCircle(p, s * 0.16, _fill);
      }
    }
    _line
      ..color = Palette.outline
      ..strokeWidth = math.max(1.5, w * 0.04);
    canvas.drawRRect(rr, _line);
  }

  void _stripes(Canvas canvas, Rect r, bool horizontal) {
    _line
      ..color = Colors.white.withValues(alpha: 0.9)
      ..strokeWidth = r.width * 0.07;
    for (final k in [0.18, 0.82]) {
      if (horizontal) {
        final y = r.top + r.height * k;
        canvas.drawLine(Offset(r.left + r.width * 0.15, y), Offset(r.right - r.width * 0.15, y), _line);
      } else {
        final x = r.left + r.width * k;
        canvas.drawLine(Offset(x, r.top + r.height * 0.15), Offset(x, r.bottom - r.height * 0.15), _line);
      }
    }
  }

  /// Little pictures so the colours can be told apart, drawn in a deeper
  /// shade of the block's own colour.
  void _drawGlyph(Canvas canvas, Offset c, double s, int i) {
    final mark = BlockColors.mark[i];
    _fill.color = mark;
    _line
      ..color = mark
      ..strokeWidth = s * 0.2;
    switch (i) {
      case 0: // yarn ball
        canvas.drawCircle(c, s * 0.8, _line);
        canvas.drawArc(Rect.fromCircle(center: c + Offset(-s * 0.5, 0), radius: s * 0.8), -0.9, 1.8, false, _line);
        canvas.drawArc(Rect.fromCircle(center: c + Offset(s * 0.5, 0), radius: s * 0.8), math.pi - 0.9, 1.8, false, _line);
      case 1: // fish
        canvas.drawOval(Rect.fromCenter(center: c + Offset(-s * 0.15, 0), width: s * 1.45, height: s * 0.95), _fill);
        canvas.drawPath(
            Path()
              ..moveTo(c.dx + s * 0.45, c.dy)
              ..lineTo(c.dx + s * 0.95, c.dy - s * 0.45)
              ..lineTo(c.dx + s * 0.95, c.dy + s * 0.45)
              ..close(),
            _fill);
        _fill.color = BlockColors.fill[1];
        canvas.drawCircle(c + Offset(-s * 0.5, -s * 0.1), s * 0.12, _fill);
      case 2: // paw
        canvas.drawOval(Rect.fromCenter(center: c + Offset(0, s * 0.3), width: s * 0.95, height: s * 0.75), _fill);
        for (final (dx, dy) in [(-0.6, -0.15), (-0.22, -0.55), (0.22, -0.55), (0.6, -0.15)]) {
          canvas.drawCircle(c + Offset(dx * s, dy * s), s * 0.22, _fill);
        }
      case 3: // catnip leaf
        final leaf = Path()
          ..moveTo(c.dx - s * 0.7, c.dy + s * 0.7)
          ..quadraticBezierTo(c.dx - s * 0.8, c.dy - s * 0.6, c.dx + s * 0.75, c.dy - s * 0.75)
          ..quadraticBezierTo(c.dx + s * 0.6, c.dy + s * 0.8, c.dx - s * 0.7, c.dy + s * 0.7)
          ..close();
        canvas.drawPath(leaf, _fill);
        _line
          ..color = BlockColors.fill[3]
          ..strokeWidth = s * 0.12;
        canvas.drawLine(c + Offset(-s * 0.55, s * 0.55), c + Offset(s * 0.45, -s * 0.45), _line);
      case 4: // bell
        final bell = Path()
          ..moveTo(c.dx - s * 0.75, c.dy + s * 0.45)
          ..quadraticBezierTo(c.dx - s * 0.6, c.dy - s * 0.8, c.dx, c.dy - s * 0.8)
          ..quadraticBezierTo(c.dx + s * 0.6, c.dy - s * 0.8, c.dx + s * 0.75, c.dy + s * 0.45)
          ..close();
        canvas.drawPath(bell, _fill);
        canvas.drawCircle(c + Offset(0, s * 0.62), s * 0.2, _fill);
      default: // heart
        final h = Path()
          ..moveTo(c.dx, c.dy + s * 0.75)
          ..cubicTo(c.dx - s * 1.2, c.dy - s * 0.1, c.dx - s * 0.5, c.dy - s * 1.0, c.dx, c.dy - s * 0.35)
          ..cubicTo(c.dx + s * 0.5, c.dy - s * 1.0, c.dx + s * 1.2, c.dy - s * 0.1, c.dx, c.dy + s * 0.75)
          ..close();
        canvas.drawPath(h, _fill);
    }
  }

  /// A moving box with the furniture drawn on it. Rarer furniture gets a
  /// ring in its rarity colour; obstacles are grey crates.
  void _drawPiece(Canvas canvas, Rect r, FurnitureKind kind, double cell,
      {bool glow = false, Junk? junk}) {
    if (junk != null) {
      _drawJunk(canvas, r, junk, cell);
      return;
    }
    final rr = RRect.fromRectAndRadius(r, Radius.circular(cell * 0.18));
    if (glow) {
      _fill.color = const Color(0x66FFF3A0);
      canvas.drawRRect(rr.inflate(cell * 0.15), _fill);
    }
    final rarity = kind.rarity;
    if (rarity != Rarity.common) {
      _fill.color = RarityColors.of(rarity);
      canvas.drawRRect(rr.inflate(cell * 0.09), _fill);
    }
    _fill.color = const Color(0xFFB98A5A);
    canvas.drawRRect(rr.shift(Offset(0, cell * 0.06)), _fill);
    _fill.color = const Color(0xFFE6BE8A);
    canvas.drawRRect(rr, _fill);
    // Tape across the top.
    _fill.color = rarity == Rarity.common ? const Color(0xFFF6DDB2) : RarityColors.of(rarity);
    canvas.drawRect(Rect.fromLTWH(r.center.dx - cell * 0.18, r.top, cell * 0.36, r.height * 0.22), _fill);
    _line
      ..color = Palette.outline
      ..strokeWidth = math.max(2, cell * 0.06);
    canvas.drawRRect(rr, _line);
    FurnitureArt.drawThumbnail(canvas, FurnitureSpec.of(kind), r.deflate(cell * 0.12));
  }

  /// An obstacle: a grey crate with an empty can or an old umbrella on it.
  void _drawJunk(Canvas canvas, Rect r, Junk junk, double cell) {
    final rr = RRect.fromRectAndRadius(r, Radius.circular(cell * 0.14));
    _fill.color = const Color(0xFF8E8A86);
    canvas.drawRRect(rr.shift(Offset(0, cell * 0.06)), _fill);
    _fill.color = const Color(0xFFBDB8B2);
    canvas.drawRRect(rr, _fill);
    // Diagonal slats.
    final slat = Paint()
      ..color = const Color(0xFFA7A29C)
      ..strokeWidth = math.max(2, cell * 0.08);
    canvas.save();
    canvas.clipRRect(rr);
    for (var y = r.top - r.width; y < r.bottom; y += cell * 0.45) {
      canvas.drawLine(Offset(r.left, y + r.width), Offset(r.right, y), slat);
    }
    canvas.restore();
    _line
      ..color = Palette.outline
      ..strokeWidth = math.max(2, cell * 0.06);
    canvas.drawRRect(rr, _line);
    final c = r.center;
    final s = cell * 0.5;
    switch (junk) {
      case Junk.can:
        // A dented tin can.
        final body = RRect.fromRectAndRadius(
            Rect.fromCenter(center: c, width: s * 0.9, height: s * 1.15), Radius.circular(s * 0.12));
        _fill.color = const Color(0xFFDCE3E8);
        canvas.drawRRect(body, _fill);
        _fill.color = const Color(0xFFFF9A8E);
        canvas.drawRect(Rect.fromCenter(center: c, width: s * 0.9, height: s * 0.42), _fill);
        canvas.drawRRect(body, _line);
        canvas.drawLine(c + Offset(s * 0.15, -s * 0.5), c + Offset(s * 0.3, -s * 0.2), _line);
      case Junk.umbrella:
        // An old folded umbrella with a crook handle.
        final top = Offset(c.dx, r.top + cell * 0.22);
        final bottom = Offset(c.dx, r.bottom - cell * 0.35);
        final canopy = Path()
          ..moveTo(top.dx, top.dy)
          ..lineTo(c.dx + s * 0.38, bottom.dy - s * 0.6)
          ..lineTo(c.dx, bottom.dy)
          ..lineTo(c.dx - s * 0.38, bottom.dy - s * 0.6)
          ..close();
        _fill.color = const Color(0xFF8FA3B8);
        canvas.drawPath(canopy, _fill);
        canvas.drawPath(canopy, _line);
        final handle = Path()
          ..moveTo(c.dx, bottom.dy)
          ..lineTo(c.dx, bottom.dy + s * 0.35)
          ..arcToPoint(Offset(c.dx - s * 0.3, bottom.dy + s * 0.35),
              radius: Radius.circular(s * 0.15));
        canvas.drawPath(handle, _line);
    }
  }

  void _text(Canvas canvas, String text, Offset center, double size, double alpha) {
    final style = TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w900,
      color: Colors.white.withValues(alpha: alpha.clamp(0.0, 1.0)),
      shadows: [
        Shadow(color: Palette.outline.withValues(alpha: alpha.clamp(0.0, 1.0)), blurRadius: 0, offset: const Offset(0, 2)),
        Shadow(color: Palette.outline.withValues(alpha: alpha.clamp(0.0, 1.0)), blurRadius: 3),
      ],
    );
    final tp = TextPainter(text: TextSpan(text: text, style: style), textDirection: TextDirection.ltr)
      ..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant BoardPainter old) => old.c != c;
}
