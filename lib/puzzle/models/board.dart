import '../../core/models/catalog.dart';

/// Special blocks made by bigger matches.
///
/// - [lineH] / [lineV]: 4 in a straight line; clears a whole row or column.
/// - [bomb]: a burst of 5 or more connected blocks; clears the 3x3 around it.
/// - [colorBomb]: 5 or more in a straight line (the rainbow block); clears
///   every block of its colour.
enum Special { none, lineH, lineV, bomb, colorBomb }

/// A coloured block on the board.
class Tile {
  Tile(this.id, this.color, [this.special = Special.none]);

  final int id;
  int color;
  Special special;
}

/// Furniture-like obstacles that drop in from stage 13. They move like
/// furniture but give nothing when they reach the bottom.
enum Junk { can, umbrella }

extension JunkInfo on Junk {
  String get label => const ['빈 깡통', '낡은 우산'][index];
  int get w => 1;
  int get h => this == Junk.can ? 1 : 2;

  /// Bonus gold for clearing it off the board: the bigger one pays more.
  int get gold => this == Junk.can ? 20 : 40;
}

/// A piece of furniture on the board, taking [w] x [h] cells, or an
/// obstacle ([junk]) that moves the same way.
class Piece {
  Piece(this.id, this.kind, this.row, this.col)
      : junk = null,
        w = FurnitureInfo.of(kind).pw,
        h = FurnitureInfo.of(kind).ph;

  Piece.obstacle(this.id, Junk this.junk, this.row, this.col)
      : kind = FurnitureKind.plant,
        w = junk.w,
        h = junk.h;

  final int id;

  /// The furniture kind. Not used for an obstacle.
  final FurnitureKind kind;

  /// Set for an obstacle: it gives nothing when it is cleared off the board.
  final Junk? junk;
  bool get isJunk => junk != null;

  final int w;
  final int h;

  Piece copy() => junk == null
      ? Piece(id, kind, row, col)
      : Piece.obstacle(id, junk!, row, col);

  /// Top-left cell.
  int row;
  int col;

  int get bottom => row + h - 1;
  bool covers(int r, int c) =>
      r >= row && r < row + h && c >= col && c < col + w;
}

typedef Cell = (int, int); // (row, col)

/// The match-3 board: a grid of blocks with furniture pieces mixed in.
/// Row 0 is the top.
///
/// A stage can cut a few cells out of the board ([holes]): those cells
/// never hold a block or furniture. Easy stages have them at the top; harder
/// ones in the middle or lower down. Blocks fall past a hole into the cells
/// below it, and the bottom two rows never have holes.
///
/// Boxes are cages fixed to a cell ([cage] = hits left). The block inside
/// is a normal block that can't be swapped; blocks fall through a cage, so
/// when room opens below, the caged block drops out and the one above
/// drops in.
class Board {
  Board(this.cols, this.rows, {Set<Cell>? holes})
      : holes = Set.unmodifiable(holes ?? const <Cell>{}),
        _hole = List.generate(cols * rows, (i) => holes?.contains((i ~/ cols, i % cols)) ?? false),
        _tiles = List.filled(cols * rows, null),
        _pieceAt = List.filled(cols * rows, null),
        _cage = List.filled(cols * rows, 0);

  final int cols;
  final int rows;

  /// Cells cut out of the board.
  final Set<Cell> holes;
  final List<bool> _hole;
  final List<Tile?> _tiles;
  final List<Piece?> _pieceAt;
  final List<int> _cage;
  final List<Piece> pieces = [];
  int nextId = 1;

  /// Furniture whose bottom edge reaches this row is collected
  /// (the guide line sits under it, one cell above the bottom).
  int get collectRow => rows - 2;

  bool inside(int r, int c) => r >= 0 && c >= 0 && r < rows && c < cols;

  /// A cell cut out of the board.
  bool isHole(int r, int c) => inside(r, c) && _hole[r * cols + c];

  /// A column with no hole anywhere: furniture comes down only through these.
  bool clearColumn(int c) {
    for (var r = 0; r < rows; r++) {
      if (_hole[r * cols + c]) return false;
    }
    return true;
  }

  /// A cell that can hold a block or furniture.
  bool usable(int r, int c) => inside(r, c) && !_hole[r * cols + c];

  Tile? tile(int r, int c) => inside(r, c) ? _tiles[r * cols + c] : null;
  Piece? piece(int r, int c) => inside(r, c) ? _pieceAt[r * cols + c] : null;
  bool isEmpty(int r, int c) =>
      usable(r, c) && _tiles[r * cols + c] == null && _pieceAt[r * cols + c] == null;

  void setTile(int r, int c, Tile? t) => _tiles[r * cols + c] = t;

  Tile newTile(int color, [Special s = Special.none]) => Tile(nextId++, color, s);

  /// Hits the box (cage) on this cell can still take; 0 = no box.
  int cage(int r, int c) => inside(r, c) ? _cage[r * cols + c] : 0;
  bool caged(int r, int c) => cage(r, c) > 0;
  void setCage(int r, int c, int hp) => _cage[r * cols + c] = hp;

  /// Every box, as (row, col, hits left).
  Iterable<(int, int, int)> get cages sync* {
    for (var i = 0; i < _cage.length; i++) {
      if (_cage[i] > 0) yield (i ~/ cols, i % cols, _cage[i]);
    }
  }

  void addPiece(Piece p) {
    pieces.add(p);
    _markPiece(p, p);
  }

  void removePiece(Piece p) {
    pieces.remove(p);
    _markPiece(p, null);
  }

  void movePiece(Piece p, int row) {
    _markPiece(p, null);
    p.row = row;
    _markPiece(p, p);
  }

  void _markPiece(Piece p, Piece? v) {
    for (var r = p.row; r < p.row + p.h; r++) {
      for (var c = p.col; c < p.col + p.w; c++) {
        if (inside(r, c)) _pieceAt[r * cols + c] = v;
      }
    }
  }

  /// A deep copy (for trying moves out).
  Board copy() {
    final b = Board(cols, rows, holes: holes)..nextId = nextId;
    for (var i = 0; i < _tiles.length; i++) {
      final t = _tiles[i];
      if (t != null) b._tiles[i] = Tile(t.id, t.color, t.special);
      b._cage[i] = _cage[i];
    }
    for (final p in pieces) {
      b.addPiece(p.copy());
    }
    return b;
  }

  /// Where each tile is, by id.
  Map<int, Cell> tilePositions() {
    final out = <int, Cell>{};
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final t = _tiles[r * cols + c];
        if (t != null) out[t.id] = (r, c);
      }
    }
    return out;
  }

  Iterable<(Tile, int, int)> get allTiles sync* {
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final t = _tiles[r * cols + c];
        if (t != null) yield (t, r, c);
      }
    }
  }

  /// Text picture of the board for tests: digits are colours, letters are
  /// furniture pieces, '.' is empty, ' ' is a hole. Boxes are not shown.
  String dump() {
    final b = StringBuffer();
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final p = piece(r, c);
        final t = tile(r, c);
        b.write(p != null
            ? String.fromCharCode(65 + p.id % 26)
            : isHole(r, c)
                ? ' '
                : t == null
                    ? '.'
                    : '${t.color}');
      }
      b.writeln();
    }
    return b.toString();
  }
}
