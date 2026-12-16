import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'furniture.dart';

/// Screen-space layout of the house, computed from the space available.
///
/// Floor positions are in grid units: x in 0..[cols], y in 0..[rows]
/// (y = 0 is where the floor meets the back wall, y = rows is the front edge).
class HouseGeometry {
  HouseGeometry._({
    required this.body,
    required this.roofPeak,
    required this.roofLeft,
    required this.roofRight,
    required this.interior,
    required this.backWall,
    required this.floor,
    required this.cols,
    required this.rows,
  });

  factory HouseGeometry.fit(Rect area, {int cols = 8, int rows = 5}) {
    // House proportions: total height (roof + body) is 1.12 to 1.42 times
    // the width; a taller house gets a deeper floor.
    const minRatio = 1.12;
    const maxRatio = 1.42;
    var width = area.width * 0.92;
    if (width * minRatio > area.height * 0.96) {
      width = area.height * 0.96 / minRatio;
    }
    width = width.clamp(120.0, 560.0);
    final totalH = (area.height * 0.96).clamp(width * minRatio, width * maxRatio);
    final left = area.center.dx - width / 2;
    final top = area.center.dy - totalH / 2;
    final roofH = width * 0.36;
    final body = Rect.fromLTWH(left, top + roofH, width, totalH - roofH);
    final wall = width * 0.055;
    final interior = Rect.fromLTRB(
      body.left + wall,
      body.top + wall * 0.6,
      body.right - wall,
      body.bottom - wall,
    );
    final backWall = Rect.fromLTRB(
      interior.left,
      interior.top,
      interior.right,
      interior.top + math.min(width * 0.3, interior.height * 0.5),
    );
    final floor = Rect.fromLTRB(
      interior.left,
      backWall.bottom,
      interior.right,
      interior.bottom,
    );
    return HouseGeometry._(
      body: body,
      roofPeak: Offset(area.center.dx, top),
      roofLeft: Offset(left - width * 0.07, body.top + wall * 0.2),
      roofRight: Offset(left + width * 1.07, body.top + wall * 0.2),
      interior: interior,
      backWall: backWall,
      floor: floor,
      cols: cols,
      rows: rows,
    );
  }

  /// Floor size in cells.
  final int cols;
  final int rows;

  final Rect body;
  final Offset roofPeak;
  final Offset roofLeft;
  final Offset roofRight;
  final Rect interior;
  final Rect backWall;
  final Rect floor;

  double get cellW => floor.width / cols;
  double get cellH => floor.height / rows;

  /// Whole house including the roof, for hit testing.
  Rect get bounds => Rect.fromLTRB(
      roofLeft.dx, roofPeak.dy, roofRight.dx, body.bottom);

  Offset floorToScreen(Offset g) =>
      Offset(floor.left + g.dx * cellW, floor.top + g.dy * cellH);

  Offset screenToFloor(Offset s) =>
      Offset((s.dx - floor.left) / cellW, (s.dy - floor.top) / cellH);

  /// Screen point where a piece of furniture touches the floor
  /// (centre of the front edge of its footprint).
  Offset baseOf(PlacedFurniture item) {
    final fp = footprintRect(item.spec, item.cell);
    return Offset(fp.center.dx, fp.bottom - fp.height * 0.25);
  }

  /// Screen rect of the furniture's footprint on the floor.
  Rect footprintRect(FurnitureSpec spec, Point<int> cell) => Rect.fromPoints(
        floorToScreen(Offset(cell.x.toDouble(), cell.y.toDouble())),
        floorToScreen(Offset(
          (cell.x + spec.cols).toDouble(),
          (cell.y + spec.rows).toDouble(),
        )),
      );

  /// Screen rect covering the drawn furniture (for touch hit testing).
  Rect visualRect(PlacedFurniture item) {
    final fp = footprintRect(item.spec, item.cell);
    if (item.spec.flat) return fp;
    final h = item.spec.height * cellW;
    final base = fp.bottom - fp.height * 0.25;
    return Rect.fromLTRB(fp.left, base - h - cellW * 0.2, fp.right,
        fp.bottom + cellH * 0.1);
  }

  /// Where the cat sits on top of a piece of furniture.
  Offset catSpotOf(PlacedFurniture item) {
    final base = baseOf(item);
    return Offset(base.dx, base.dy - (item.spec.catSpotHeight ?? 0) * cellW);
  }

  /// Size of the cat, in logical pixels (roughly its body length).
  double get catSize => (cellW + floor.width / 8) / 2 * 1.7;

  /// Grid cell to snap a dragged item to, given where the finger is.
  /// [screen] is where the centre of the footprint should go.
  Point<int> snapCell(FurnitureSpec spec, Offset screen) {
    final g = screenToFloor(screen);
    final x = (g.dx - spec.cols / 2).round();
    final y = (g.dy - spec.rows / 2).round();
    return Point(x, y);
  }
}
