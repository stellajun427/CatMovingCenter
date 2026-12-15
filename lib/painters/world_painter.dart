import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../game/cat.dart';
import '../game/furniture.dart';
import '../game/house_geometry.dart';
import '../game/room.dart';
import 'cat_art.dart';
import 'furniture_art.dart';
import 'house_art.dart';
import 'scenery_art.dart';

/// What is being dragged, for drawing the preview.
class DragGhost {
  const DragGhost({
    required this.spec,
    required this.center,
    this.cell,
    this.ok = false,
    this.hiddenId,
  });

  final FurnitureSpec spec;

  /// Screen position of the footprint centre, when not snapped to the floor.
  final Offset center;

  /// Snapped cell if the item is over the floor.
  final Point<int>? cell;
  final bool ok;

  /// Placed item that is being moved (not drawn in its old place).
  final int? hiddenId;
}

/// Everything the scene painter needs. The home screen updates it in place,
/// so the scene can repaint every frame without rebuilding any widgets.
class WorldScene {
  WorldScene({required this.room, required this.cat});

  final Room room;
  final Cat cat;
  HouseGeometry? geometry;
  double time = 0;
  bool editMode = false;
  int? selectedId;
  DragGhost? ghost;
  double horizon = 0.62;
}

/// Paints the whole scene: sky, house, furniture, cat and drag preview.
class WorldPainter extends CustomPainter {
  WorldPainter(this.scene, {super.repaint});

  final WorldScene scene;

  HouseGeometry get geometry => scene.geometry!;
  Room get room => scene.room;
  Cat get cat => scene.cat;
  double get time => scene.time;
  bool get editMode => scene.editMode;
  int? get selectedId => scene.selectedId;
  DragGhost? get ghost => scene.ghost;
  double get horizon => scene.horizon;

  @override
  void paint(Canvas canvas, Size size) {
    if (scene.geometry == null) return;
    final g = geometry;
    SceneryArt.draw(canvas, size, time, horizon: horizon);
    HouseArt.drawBack(canvas, g, time, showGrid: editMode);

    // Interleave furniture and cat by depth.
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(
        g.interior.left, g.interior.top, g.interior.right, g.interior.bottom + 2));
    final items = room.drawOrder.where((p) => p.id != ghost?.hiddenId).toList();
    var catDrawn = false;
    final catOnItem = cat.drawnOn;
    final catFree = cat.isHeld || cat.mode == CatMode.falling;

    void drawCat() {
      if (catDrawn || catFree) return;
      _drawCat(canvas);
      catDrawn = true;
    }

    for (final item in items) {
      if (catOnItem == null && !item.spec.flat && item.depth > cat.depth) {
        drawCat();
      }
      _drawItem(canvas, item);
      if (catOnItem != null && catOnItem.id == item.id) drawCat();
    }
    drawCat();
    canvas.restore();

    HouseArt.drawFront(canvas, g);

    // Selected outline.
    if (editMode && selectedId != null) {
      for (final item in room.placed) {
        if (item.id == selectedId && item.id != ghost?.hiddenId) {
          final r = g.visualRect(item).inflate(4);
          canvas.drawRRect(
              RRect.fromRectAndRadius(r, const Radius.circular(10)),
              Paint()
                ..style = PaintingStyle.stroke
                ..strokeWidth = 3
                ..color = Colors.white);
        }
      }
    }

    if (ghost != null) _drawGhost(canvas, ghost!);

    if (cat.isHeld) {
      // Show where the cat will land.
      final (spot, point) = cat.landingFor(g, room);
      final w = g.catSize * (spot != null ? 0.9 : 0.75);
      canvas.drawOval(
          Rect.fromCenter(center: point, width: w, height: w * 0.28),
          Paint()..color = const Color(0x33000000));
      if (spot != null) {
        canvas.drawOval(
            Rect.fromCenter(center: point, width: w * 1.15, height: w * 0.38),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2.5
              ..color = Colors.white.withValues(alpha: 0.9));
      }
    }
    if (catFree) _drawCat(canvas);
    _drawParticles(canvas);
    _drawBubble(canvas);
  }

  void _drawItem(Canvas canvas, PlacedFurniture item) {
    FurnitureArt.draw(canvas, item.spec,
        geometry.footprintRect(item.spec, item.cell), geometry.cellW,
        time: time);
  }

  void _drawCat(Canvas canvas) {
    final k = cat.grabScale;
    if (k != 1) {
      canvas.save();
      canvas.translate(cat.anchor.dx, cat.anchor.dy);
      canvas.scale(k);
      canvas.translate(-cat.anchor.dx, -cat.anchor.dy);
    }
    CatArt.draw(
      canvas,
      anchor: cat.anchor,
      size: geometry.catSize,
      pose: cat.pose,
      face: cat.face,
      facing: cat.facing,
      walkPhase: cat.walkPhase,
      time: cat.time,
      swing: cat.swing,
      squash: cat.squash,
      hop: cat.hop,
    );
    if (k != 1) canvas.restore();
  }

  void _drawGhost(Canvas canvas, DragGhost gh) {
    final g = geometry;
    final cw = g.cellW;
    Rect fp;
    if (gh.cell != null) {
      fp = g.footprintRect(gh.spec, gh.cell!);
      final tile = RRect.fromRectAndRadius(fp, Radius.circular(cw * 0.15));
      canvas.drawRRect(tile,
          Paint()..color = (gh.ok ? Palette.ok : Palette.bad).withValues(alpha: 0.45));
      canvas.drawRRect(
          tile,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..color = gh.ok ? Palette.ok : Palette.bad);
    } else {
      fp = Rect.fromCenter(
          center: gh.center, width: gh.spec.cols * cw, height: gh.spec.rows * g.cellH);
    }
    canvas.saveLayer(null, Paint()..color = const Color(0xD0FFFFFF));
    FurnitureArt.draw(canvas, gh.spec, fp, cw, time: time);
    canvas.restore();
  }

  void _drawParticles(Canvas canvas) {
    for (final p in cat.particles) {
      final t = p.age / p.life;
      final a = (1 - t).clamp(0.0, 1.0);
      switch (p.kind) {
        case 'heart':
          _heart(canvas, p.pos, 9 + t * 4, Palette.heart.withValues(alpha: a));
          break;
        case 'dust':
          canvas.drawCircle(p.pos, 4 + t * 6,
              Paint()..color = Colors.white.withValues(alpha: 0.85 * a));
          break;
        case 'z':
          _text(canvas, 'z', p.pos, 13 + t * 6,
              Palette.textSoft.withValues(alpha: a), bold: true);
          break;
      }
    }
  }

  void _drawBubble(Canvas canvas) {
    final text = cat.bubble;
    if (text == null) return;
    final s = geometry.catSize;
    final tp = TextPainter(
      text: TextSpan(
          text: text,
          style: const TextStyle(
              color: Palette.text, fontSize: 14, fontWeight: FontWeight.w800)),
      textDirection: TextDirection.ltr,
    )..layout();
    final top = cat.isHeld || cat.mode == CatMode.falling
        ? cat.anchor.dy - s * 0.35
        : cat.anchor.dy - s * 1.25 - cat.hop * s * 0.25;
    final box = Rect.fromCenter(
        center: Offset(cat.anchor.dx + s * 0.45 * cat.facing, top - tp.height / 2 - 6),
        width: tp.width + 18,
        height: tp.height + 10);
    final rr = RRect.fromRectAndRadius(box, Radius.circular(box.height / 2));
    final tail = Path()
      ..moveTo(box.center.dx - 6 * cat.facing, box.bottom - 1)
      ..lineTo(box.center.dx - 12 * cat.facing, box.bottom + 7)
      ..lineTo(box.center.dx + 2 * cat.facing, box.bottom - 1)
      ..close();
    final fill = Paint()..color = Colors.white;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Palette.outline;
    canvas.drawPath(tail, fill);
    canvas.drawPath(tail, line);
    canvas.drawRRect(rr, fill);
    canvas.drawRRect(rr, line);
    canvas.drawRect(
        Rect.fromLTRB(box.center.dx - 10, box.bottom - 3, box.center.dx + 10, box.bottom - 0.5),
        fill);
    tp.paint(canvas, box.center - Offset(tp.width / 2, tp.height / 2));
  }

  static void _heart(Canvas c, Offset p, double s, Color color) {
    final path = Path()
      ..moveTo(p.dx, p.dy + s * 0.35)
      ..cubicTo(p.dx - s, p.dy - s * 0.3, p.dx - s * 0.45, p.dy - s * 1.0, p.dx,
          p.dy - s * 0.45)
      ..cubicTo(p.dx + s * 0.45, p.dy - s * 1.0, p.dx + s, p.dy - s * 0.3, p.dx,
          p.dy + s * 0.35)
      ..close();
    c.drawPath(path, Paint()..color = color);
  }

  static void _text(Canvas c, String s, Offset p, double size, Color color,
      {bool bold = false}) {
    final tp = TextPainter(
      text: TextSpan(
          text: s,
          style: TextStyle(
              color: color,
              fontSize: size,
              fontWeight: bold ? FontWeight.w900 : FontWeight.w500)),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(c, p - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}
