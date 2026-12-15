import 'furniture.dart';

/// The furniture layout of the house, on a simple floor grid.
class Room {
  Room() {
    for (final spec in FurnitureSpec.all) {
      _owned[spec.kind] = 1;
    }
    // A cosy starting room: a rug and a cushion are already set out.
    place(FurnitureKind.rug, const Point(1, 2));
    place(FurnitureKind.cushion, const Point(5, 3));
  }

  static const cols = 8;
  static const rows = 5;

  final Map<FurnitureKind, int> _owned = {};
  final List<PlacedFurniture> placed = [];
  int _nextId = 1;

  int owned(FurnitureKind kind) => _owned[kind] ?? 0;

  int placedCount(FurnitureKind kind) =>
      placed.where((p) => p.spec.kind == kind).length;

  /// How many of [kind] are still in the inventory (not in the room).
  int available(FurnitureKind kind) => owned(kind) - placedCount(kind);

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
