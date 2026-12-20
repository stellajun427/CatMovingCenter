import '../../core/models/catalog.dart';

/// Special blocks made by bigger matches.
///
/// - [lineH] / [lineV]: 4 in a row; clears a whole row or column.
/// - [bomb]: 5 in a row; clears the 3x3 around it.
/// - [colorBomb]: an L or T shape; clears every block of its colour.
enum Special { none, lineH, lineV, bomb, colorBomb }

/// A coloured block on the board, or a box blocker ([isBox]).
class Tile {
  Tile(this.id, this.color, [this.special = Special.none, this.hp = 0]);

  /// A box: no colour, can't be moved or matched, and breaks only when
  /// blocks next to it are cleared ([hp] hits).
  Tile.box(this.id, this.hp)
      : color = boxColor,
        special = Special.none;

  static const boxColor = -1;

  final int id;
  int color;
  Special special;

  /// Hits a box can still take (0 for normal blocks).
  int hp;

  bool get isBox => color == boxColor;
}

/// Furniture-like obstacles that drop in from stage 13. They move like
/// furniture but give nothing when they reach the bottom.
enum Junk { can, umbrella }

extension JunkInfo on Junk {
  String get label => const ['빈 깡통', '낡은 우산'][index];
  int get w => 1;
  int get h => this == Junk.can ? 1 : 2;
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
class Board {
  Board(this.cols, this.rows)
      : _tiles = List.filled(cols * rows, null),
        _pieceAt = List.filled(cols * rows, null);

  final int cols;
  final int rows;
  final List<Tile?> _tiles;
  final List<Piece?> _pieceAt;
  final List<Piece> pieces = [];
  int nextId = 1;

  /// Furniture whose bottom edge reaches this row is collected
  /// (the guide line sits under it, one cell above the bottom).
  int get collectRow => rows - 2;

  bool inside(int r, int c) => r >= 0 && c >= 0 && r < rows && c < cols;

  Tile? tile(int r, int c) => inside(r, c) ? _tiles[r * cols + c] : null;
  Piece? piece(int r, int c) => inside(r, c) ? _pieceAt[r * cols + c] : null;
  bool isEmpty(int r, int c) =>
      inside(r, c) && _tiles[r * cols + c] == null && _pieceAt[r * cols + c] == null;

  void setTile(int r, int c, Tile? t) => _tiles[r * cols + c] = t;

  Tile newTile(int color, [Special s = Special.none]) => Tile(nextId++, color, s);
  Tile newBox(int hp) => Tile.box(nextId++, hp);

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
    final b = Board(cols, rows)..nextId = nextId;
    for (var i = 0; i < _tiles.length; i++) {
      final t = _tiles[i];
      if (t != null) b._tiles[i] = Tile(t.id, t.color, t.special, t.hp);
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
  /// furniture pieces, '.' is empty.
  String dump() {
    final b = StringBuffer();
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final p = piece(r, c);
        final t = tile(r, c);
        b.write(p != null
            ? String.fromCharCode(65 + p.id % 26)
            : t == null
                ? '.'
                : t.isBox
                    ? '#'
                    : '${t.color}');
      }
      b.writeln();
    }
    return b.toString();
  }
}
