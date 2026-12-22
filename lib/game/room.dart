import 'furniture.dart';

/// The furniture layout of the house, on a simple floor grid.
class Room {
  /// A room of [cols] x [rows] floor cells. [owned] is the player's
  /// furniture count (shared with the save data, so it stays in sync).
  /// [elsewhere] counts pieces of a kind standing in the player's other
  /// houses, so one piece can't stand in two houses at once.
  Room({
    this.cols = 8,
    this.rows = 5,
    Map<FurnitureKind, int>? owned,
    int Function(FurnitureKind kind)? elsewhere,
  })  : _owned = owned ?? {for (final k in FurnitureKindRarity.commons) k: 1},
        _elsewhere = elsewhere;

  /// A cosy starting room: a rug and a cushion are already set out.
  factory Room.sample() {
    final r = Room();
    r.place(FurnitureKind.rug, const Point(1, 2));
    r.place(FurnitureKind.cushion, const Point(5, 3));
    return r;
  }

  /// Floor size in cells. It grows when the house is made bigger.
  int cols;
  int rows;

  final Map<FurnitureKind, int> _owned;
  final int Function(FurnitureKind kind)? _elsewhere;
  final List<PlacedFurniture> placed = [];
  int _nextId = 1;

  int owned(FurnitureKind kind) => _owned[kind] ?? 0;

  int placedCount(FurnitureKind kind) =>
      placed.where((p) => p.spec.kind == kind).length;

  /// Pieces of [kind] standing in other houses.
  int elsewhere(FurnitureKind kind) => _elsewhere?.call(kind) ?? 0;

  /// How many of [kind] can still be set out: each kind stands only once,
  /// across all houses together, however many copies are owned.
  int available(FurnitureKind kind) {
    if (owned(kind) <= 0) return 0;
    return placedCount(kind) + elsewhere(kind) > 0 ? 0 : 1;
  }

  /// A piece of [kind] already stands in this house or another one.
  bool standing(FurnitureKind kind) => placedCount(kind) + elsewhere(kind) > 0;

  bool inBounds(FurnitureSpec spec, Point<int> cell) =>
      cell.x >= 0 &&
      cell.y >= 0 &&
      cell.x + spec.cols <= cols &&
      cell.y + spec.rows <= rows;

  /// Whether [spec] can stand at [cell]. Flat items (rugs) may only overlap
  /// solid items, never other rugs; solid items may not overlap each other.
  bool canPlace(FurnitureSpec spec, Point<int> cell, {int? ignoreId}) {
    if (!inBounds(spec, cell)) return false;
    final rect = PlacedFurniture(id: -1, spec: spec, cell: cell).footprint;
    for (final p in placed) {
      if (p.id == ignoreId) continue;
      if (p.spec.flat != spec.flat) continue;
      final o = p.footprint;
      final overlaps = rect.left < o.right &&
          o.left < rect.right &&
          rect.top < o.bottom &&
          o.top < rect.bottom;
      if (overlaps) return false;
    }
    return true;
  }

  PlacedFurniture? place(FurnitureKind kind, Point<int> cell) {
    final spec = FurnitureSpec.of(kind);
    if (available(kind) <= 0 || !canPlace(spec, cell)) return null;
    final item = PlacedFurniture(id: _nextId++, spec: spec, cell: cell);
    placed.add(item);
    return item;
  }

  bool move(PlacedFurniture item, Point<int> cell) {
    if (!canPlace(item.spec, cell, ignoreId: item.id)) return false;
    item.cell = cell;
    return true;
  }

  void remove(PlacedFurniture item) => placed.remove(item);

  /// Makes the floor bigger. Furniture keeps its cells (the room only grows).
  void resize(int newCols, int newRows) {
    cols = newCols;
    rows = newRows;
  }

  /// Puts [kind] on the first free spot, front-middle first.
  PlacedFurniture? placeAnywhere(FurnitureKind kind) {
    final spec = FurnitureSpec.of(kind);
    final mid = rows ~/ 2;
    final order = <int>[mid];
    for (var d = 1; d < rows; d++) {
      order
        ..add(mid - d)
        ..add(mid + d);
    }
    for (final y in order) {
      if (y < 0 || y + spec.rows > rows) continue;
      for (var dx = 0; dx <= cols; dx++) {
        for (final sign in [1, -1]) {
          final x = (cols - spec.cols) ~/ 2 + dx * sign;
          if (x < 0 || x + spec.cols > cols) continue;
          final p = place(kind, Point(x, y));
          if (p != null) return p;
        }
      }
    }
    return null;
  }

  /// Furniture in draw order: rugs first, then back to front.
  List<PlacedFurniture> get drawOrder {
    final list = [...placed];
    list.sort((a, b) {
      if (a.spec.flat != b.spec.flat) return a.spec.flat ? -1 : 1;
      final d = a.depth.compareTo(b.depth);
      if (d != 0) return d;
      return a.id.compareTo(b.id);
    });
    return list;
  }

  /// Items the cat can climb onto.
  List<PlacedFurniture> get catSpots =>
      placed.where((p) => p.spec.catSpotHeight != null).toList();

  /// Whether the floor cell is covered by solid furniture.
  bool cellBlocked(int x, int y) {
    for (final p in placed) {
      if (p.spec.flat) continue;
      final f = p.footprint;
      if (x >= f.left && x < f.right && y >= f.top && y < f.bottom) {
        return true;
      }
    }
    return false;
  }
}
