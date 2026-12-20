import 'package:material_ui/material_ui.dart';

import '../core/models/catalog.dart';

export '../core/models/catalog.dart'
    show FurnitureKind, FurnitureInfo, Rarity, RarityInfo, FurnitureKindRarity, furnitureShapes;

/// Static description of a furniture kind.
class FurnitureSpec {
  const FurnitureSpec({
    required this.kind,
    required this.cols,
    required this.rows,
    required this.height,
    this.flat = false,
    this.catSpotHeight,
    this.catSpotSleeps = false,
  });

  final FurnitureKind kind;

  /// Name shown to the player (same as in the puzzle).
  String get name => FurnitureInfo.of(kind).name;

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
      cols: 2,
      rows: 1,
      height: 2.8,
      catSpotHeight: 2.5,
    ),
    FurnitureSpec(
      kind: FurnitureKind.cushion,
      cols: 2,
      rows: 1,
      height: 0.55,
      catSpotHeight: 0.35,
      catSpotSleeps: true,
    ),
    FurnitureSpec(
      kind: FurnitureKind.sofa,
      cols: 3,
      rows: 1,
      height: 1.7,
      catSpotHeight: 0.85,
    ),
    FurnitureSpec(
      kind: FurnitureKind.rug,
      cols: 3,
      rows: 2,
      height: 0,
      flat: true,
    ),
    FurnitureSpec(
      kind: FurnitureKind.plant,
      cols: 1,
      rows: 1,
      height: 2.1,
    ),
    FurnitureSpec(
      kind: FurnitureKind.bookshelf,
      cols: 2,
      rows: 1,
      height: 2.2,
      catSpotHeight: 2.2,
    ),
    FurnitureSpec(
      kind: FurnitureKind.lamp,
      cols: 1,
      rows: 1,
      height: 2.5,
    ),
    FurnitureSpec(
      kind: FurnitureKind.catHouse,
      cols: 2,
      rows: 2,
      height: 1.9,
      catSpotHeight: 1.72,
      catSpotSleeps: true,
    ),
  ];

  /// The spec for [kind]: the shape of its 일반 kind, with [kind] kept so
  /// the art can show its rarity.
  static FurnitureSpec of(FurnitureKind kind) =>
      _byKind[kind] ??= all.firstWhere((s) => s.kind == kind.base)._as(kind);

  static final _byKind = <FurnitureKind, FurnitureSpec>{};

  FurnitureSpec _as(FurnitureKind k) => k == kind
      ? this
      : FurnitureSpec(
          kind: k,
          cols: cols,
          rows: rows,
          height: height,
          flat: flat,
          catSpotHeight: catSpotHeight,
          catSpotSleeps: catSpotSleeps,
        );

  /// The specs in the same order as the furniture catalog (small to big).
  static List<FurnitureSpec> get catalogOrder =>
      [for (final k in FurnitureKind.values) of(k)];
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
