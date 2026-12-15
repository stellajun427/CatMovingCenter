import 'package:material_ui/material_ui.dart';

/// Kinds of sample furniture available in the 가구 tab.
enum FurnitureKind { catTower, cushion, sofa, rug, plant, bookshelf }

/// Static description of a furniture kind.
class FurnitureSpec {
  const FurnitureSpec({
    required this.kind,
    required this.name,
    required this.cols,
    required this.rows,
    required this.height,
    this.flat = false,
    this.catSpotHeight,
    this.catSpotSleeps = false,
  });

  final FurnitureKind kind;
  final String name;

  /// Footprint on the floor grid, in cells.
  final int cols;
  final int rows;

  /// Visual height above the floor, in cell widths.
  final double height;

  /// Flat items (rugs) lie on the floor, never block other items and are
  /// always drawn underneath everything else.
  final bool flat;

  /// If not null the cat can sit on this item, this many cell widths above
  /// the floor.
  final double? catSpotHeight;

  /// Whether the cat curls up and sleeps here instead of sitting.
  final bool catSpotSleeps;

  static const all = <FurnitureSpec>[
    FurnitureSpec(
      kind: FurnitureKind.catTower,
      name: '캣타워',
      cols: 2,
      rows: 1,
      height: 2.8,
      catSpotHeight: 2.5,
    ),
    FurnitureSpec(
      kind: FurnitureKind.cushion,
      name: '폭신 방석',
      cols: 2,
      rows: 1,
      height: 0.55,
      catSpotHeight: 0.35,
      catSpotSleeps: true,
    ),
    FurnitureSpec(
      kind: FurnitureKind.sofa,
      name: '하늘 소파',
      cols: 3,
      rows: 1,
      height: 1.7,
      catSpotHeight: 0.85,
    ),
    FurnitureSpec(
      kind: FurnitureKind.rug,
      name: '보라 러그',
      cols: 3,
      rows: 2,
      height: 0,
      flat: true,
    ),
    FurnitureSpec(
      kind: FurnitureKind.plant,
      name: '몬스테라 화분',
      cols: 1,
      rows: 1,
      height: 2.1,
    ),
    FurnitureSpec(
      kind: FurnitureKind.bookshelf,
      name: '작은 책장',
      cols: 2,
      rows: 1,
      height: 2.2,
      catSpotHeight: 2.2,
    ),
  ];

  static FurnitureSpec of(FurnitureKind kind) =>
      all.firstWhere((s) => s.kind == kind);
}

/// A piece of furniture placed in the room.
class PlacedFurniture {
  PlacedFurniture({required this.id, required this.spec, required this.cell});

  final int id;
  final FurnitureSpec spec;

  /// Back-left cell of the footprint.
  Point<int> cell;

  Rect get footprint => Rect.fromLTWH(
        cell.x.toDouble(),
        cell.y.toDouble(),
        spec.cols.toDouble(),
        spec.rows.toDouble(),
      );

  /// Floor depth used for draw ordering (front edge of the footprint).
  double get depth => cell.y + spec.rows.toDouble();
}

/// A simple integer point (dart:math's Point is fine but keeps imports light).
@immutable
class Point<T extends num> {
  const Point(this.x, this.y);
  final T x;
  final T y;

  @override
  bool operator ==(Object other) =>
      other is Point && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(x, y);

  @override
  String toString() => 'Point($x, $y)';
}
