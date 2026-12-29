import 'dart:math' as math;

import '../../core/models/catalog.dart';
import '../models/board.dart';

/// Blocks to remove after a match, and the special blocks it makes.
class MatchResult {
  MatchResult(this.cells, this.spawns);
  final Set<Cell> cells;

  /// Cell -> special block made there (it stays on the board).
  final Map<Cell, Special> spawns;

  bool get isEmpty => cells.isEmpty;
}

/// A removed block, with where it was (for the pop animation).
class Removed {
  Removed(this.tile, this.row, this.col);
  final Tile tile;
  final int row;
  final int col;
}

/// A special block going off (for the flash effect).
class Blast {
  Blast(this.special, this.row, this.col);
  final Special special;
  final int row;
  final int col;
}

/// A box (cage) that took a hit: where it is and the hits it has left
/// (0 = it broke and the block inside is free).
class CageHit {
  CageHit(this.row, this.col, this.hpLeft);
  final int row;
  final int col;
  final int hpLeft;
  bool get broke => hpLeft <= 0;
}

class ClearResult {
  final List<Removed> removed = [];
  final List<Blast> blasts = [];

  /// Boxes that took a hit (one per clear at most).
  final List<CageHit> cageHits = [];
}

/// A new block that drops in from above the board.
class Spawned {
  Spawned(this.tile, this.row, this.col, this.startRow);
  final Tile tile;
  final int row;
  final int col;

  /// Row it starts falling from (negative = above the board).
  final double startRow;
}

/// The 3-match rules. Pure Dart, works on a [Board].
class PuzzleService {
  PuzzleService({math.Random? random}) : rng = random ?? math.Random();

  final math.Random rng;

  // ---------------------------------------------------------------- setup

  /// A full board of blocks with no ready-made matches and at least one move.
  /// [holes] are cells cut out of the board (see [Board.holes]).
  Board generate(int cols, int rows, int colors, {Set<Cell>? holes}) {
    final b = Board(cols, rows, holes: holes);
    for (var tries = 0; tries < 50; tries++) {
      for (var r = 0; r < rows; r++) {
        for (var c = 0; c < cols; c++) {
          if (b.usable(r, c)) b.setTile(r, c, b.newTile(_safeColor(b, r, c, colors)));
        }
      }
      if (hasMove(b)) break;
    }
    return b;
  }

  int _safeColor(Board b, int r, int c, int colors) {
    for (var i = 0; i < 20; i++) {
      final k = rng.nextInt(colors);
      final left = c >= 2 &&
          b.tile(r, c - 1)?.color == k &&
          b.tile(r, c - 2)?.color == k;
      final up = r >= 2 &&
          b.tile(r - 1, c)?.color == k &&
          b.tile(r - 2, c)?.color == k;
      if (!left && !up) return k;
    }
    return rng.nextInt(colors);
  }

  // ---------------------------------------------------------------- swaps

  bool adjacent(Cell a, Cell b) =>
      (a.$1 - b.$1).abs() + (a.$2 - b.$2).abs() == 1;

  bool canSwapCells(Board b, Cell a, Cell c) {
    if (!adjacent(a, c)) return false;
    final ta = b.tile(a.$1, a.$2);
    final tc = b.tile(c.$1, c.$2);
    // A block inside a box can't be moved.
    return ta != null &&
        tc != null &&
        !b.caged(a.$1, a.$2) &&
        !b.caged(c.$1, c.$2);
  }

  /// Puts the stage's boxes (row, col, hits) on the board, keeping at
  /// least one move.
  void placeCages(Board b, List<(int, int, int)> cages, int colors) {
    if (cages.isEmpty) return;
    for (final (r, c, hp) in cages) {
      if (b.usable(r, c)) b.setCage(r, c, hp);
    }
    if (!hasMove(b)) shuffle(b, colors);
  }

  void swap(Board b, Cell a, Cell c) {
    final ta = b.tile(a.$1, a.$2);
    final tc = b.tile(c.$1, c.$2);
    b.setTile(a.$1, a.$2, tc);
    b.setTile(c.$1, c.$2, ta);
  }

  /// Does the block at (r, c) sit in a line of 3 or more?
  bool matchAt(Board b, int r, int c) {
    final t = b.tile(r, c);
    if (t == null) return false;
    int run(int dr, int dc) {
      var n = 0;
      var rr = r + dr, cc = c + dc;
      while (b.tile(rr, cc)?.color == t.color) {
        n++;
        rr += dr;
        cc += dc;
      }
      return n;
    }

    return run(0, -1) + run(0, 1) >= 2 || run(-1, 0) + run(1, 0) >= 2;
  }

  /// Would swapping [a] and [c] make a match?
  bool swapMakesMatch(Board b, Cell a, Cell c) {
    if (!canSwapCells(b, a, c)) return false;
    swap(b, a, c);
    final ok = matchAt(b, a.$1, a.$2) || matchAt(b, c.$1, c.$2);
    swap(b, a, c);
    return ok;
  }

  /// A swap that makes a match, or null if there is none.
  (Cell, Cell)? findMove(Board b) {
    for (var r = 0; r < b.rows; r++) {
      for (var c = 0; c < b.cols; c++) {
        for (final n in [(r, c + 1), (r + 1, c)]) {
          if (swapMakesMatch(b, (r, c), n)) return ((r, c), n);
        }
      }
    }
    return null;
  }

  bool hasMove(Board b) => findMove(b) != null;

  /// Mixes the colours of the blocks (furniture stays put) until there is a
  /// move and no ready-made match.
  void shuffle(Board b, int colors) {
    final cells = [for (final (_, r, c) in b.allTiles) (r, c)];
    for (var tries = 0; tries < 200; tries++) {
      final cs = [for (final (r, c) in cells) b.tile(r, c)!.color]..shuffle(rng);
      for (var i = 0; i < cells.length; i++) {
        b.tile(cells[i].$1, cells[i].$2)!.color = cs[i];
      }
      if (findMatches(b).isEmpty && hasMove(b)) return;
    }
    // Fall back to fresh colours.
    for (var tries = 0; tries < 50; tries++) {
      for (final (r, c) in cells) {
        b.tile(r, c)!.color = _safeColor(b, r, c, colors);
      }
      if (hasMove(b)) return;
    }
  }

  // -------------------------------------------------------------- matches

  /// Every line of 3+ on the board, together with every block of the same
  /// colour connected to it (a T, an L, a 1x3 with a 1x2 stuck to it ... all
  /// burst at once). [swapped] cells are preferred as the place where a
  /// special block is made.
  ///
  /// Special block made by each burst, best first:
  /// - 5 or more in a straight line: [Special.colorBomb] (rainbow)
  /// - 4 in a straight line: [Special.lineH] / [Special.lineV]
  /// - 5 or more blocks in the burst: [Special.bomb] (3x3)
  MatchResult findMatches(Board b, {Set<Cell> swapped = const {}}) {
    final runs = <(List<Cell>, bool)>[]; // (cells, horizontal)
    for (var r = 0; r < b.rows; r++) {
      var c = 0;
      while (c < b.cols) {
        final t = b.tile(r, c);
        if (t == null) {
          c++;
          continue;
        }
        var e = c + 1;
        while (b.tile(r, e)?.color == t.color) {
          e++;
        }
        if (e - c >= 3) runs.add(([for (var x = c; x < e; x++) (r, x)], true));
        c = e;
      }
    }
    for (var c = 0; c < b.cols; c++) {
      var r = 0;
      while (r < b.rows) {
        final t = b.tile(r, c);
        if (t == null) {
          r++;
          continue;
        }
        var e = r + 1;
        while (b.tile(e, c)?.color == t.color) {
          e++;
        }
        if (e - r >= 3) runs.add(([for (var y = r; y < e; y++) (y, c)], false));
        r = e;
      }
    }
    final cells = <Cell>{};
    final spawns = <Cell, Special>{};
    if (runs.isEmpty) return MatchResult(cells, spawns);

    // Each burst: the blocks of one colour connected to a line of 3+.
    final burstOf = <Cell, int>{};
    final bursts = <Set<Cell>>[];
    for (final (run, _) in runs) {
      final start = run.first;
      if (burstOf.containsKey(start)) continue;
      final color = b.tile(start.$1, start.$2)!.color;
      final burst = <Cell>{start};
      final todo = [start];
      while (todo.isNotEmpty) {
        final (r, c) = todo.removeLast();
        for (final n in [(r, c - 1), (r, c + 1), (r - 1, c), (r + 1, c)]) {
          if (b.tile(n.$1, n.$2)?.color == color && burst.add(n)) todo.add(n);
        }
      }
      for (final x in burst) {
        burstOf[x] = bursts.length;
      }
      bursts.add(burst);
    }
    for (var i = 0; i < bursts.length; i++) {
      final burst = bursts[i];
      cells.addAll(burst);
      final lines = [for (final run in runs) if (burstOf[run.$1.first] == i) run];
      final longest = lines.reduce((a, z) => a.$1.length >= z.$1.length ? a : z);
      Special make = Special.none;
      if (longest.$1.length >= 5) {
        make = Special.colorBomb;
      } else if (longest.$1.length == 4) {
        // A horizontal 4 makes a block that clears its column, and the other
        // way round.
        make = longest.$2 ? Special.lineV : Special.lineH;
      } else if (burst.length >= 5) {
        make = Special.bomb;
      }
      if (make == Special.none) continue;
      // Where the special block appears: the swapped block, else the middle
      // of the longest line (for a bomb, where two lines cross), else any
      // free block of the burst. Never inside a box or on another special.
      final crossing = [
        for (final x in burst)
          if (lines.where((l) => l.$1.contains(x)).length >= 2) x,
      ];
      final mid = longest.$1[longest.$1.length ~/ 2];
      final order = <Cell>[
        ...burst.where(swapped.contains),
        if (make == Special.bomb) ...crossing,
        mid,
        ...longest.$1,
        ...burst,
      ];
      for (final at in order) {
        if (b.caged(at.$1, at.$2)) continue;
        if (b.tile(at.$1, at.$2)?.special != Special.none) continue;
        spawns[at] = make;
        break;
      }
    }
    return MatchResult(cells, spawns);
  }

  /// Removes matched blocks; special blocks that are removed go off and
  /// take more blocks with them. Furniture is never hit, and a block under
  /// furniture breaks only like any other block (matched or blasted).
  ///
  /// Boxes take one hit per clear when the block inside is matched or
  /// blasted, or a block next to them is cleared. The block inside a box
  /// stays until the box breaks.
  ClearResult clear(Board b, MatchResult m) {
    final out = ClearResult();
    final queue = [...m.cells];
    final done = <Cell>{};
    final cleared = <Cell>{};
    final hit = <Cell>{};
    while (queue.isNotEmpty) {
      final cell = queue.removeLast();
      if (!done.add(cell)) continue;
      final (r, c) = cell;
      final t = b.tile(r, c);
      if (t == null) continue;
      if (b.caged(r, c)) {
        hit.add(cell);
        continue;
      }
      cleared.add(cell);
      if (m.spawns.containsKey(cell)) continue; // becomes a special block
      if (t.special != Special.none) {
        out.blasts.add(Blast(t.special, r, c));
        queue.addAll(blastCells(b, t.special, r, c));
      }
      out.removed.add(Removed(t, r, c));
      b.setTile(r, c, null);
    }
    for (final e in m.spawns.entries) {
      b.tile(e.key.$1, e.key.$2)?.special = e.value;
    }
    for (final (r, c) in cleared) {
      for (final n in [(r, c - 1), (r, c + 1), (r + 1, c), (r - 1, c)]) {
        if (b.caged(n.$1, n.$2) && b.piece(n.$1, n.$2) == null) hit.add(n);
      }
    }
    for (final (r, c) in hit) {
      _hitCage(b, r, c, out);
    }
    return out;
  }

  void _hitCage(Board b, int r, int c, ClearResult out) {
    final hp = b.cage(r, c) - 1;
    b.setCage(r, c, hp < 0 ? 0 : hp);
    out.cageHits.add(CageHit(r, c, hp));
  }

  /// 냥냥펀치: breaks the block at ([r], [c]). A special block goes off, a
  /// box takes one hit. Furniture can't be hit. Returns null when there is
  /// nothing to break there.
  ClearResult? punch(Board b, int r, int c) {
    if (b.piece(r, c) != null) return null;
    final t = b.tile(r, c);
    if (t == null) return null;
    if (b.caged(r, c)) {
      final out = ClearResult();
      _hitCage(b, r, c, out);
      return out;
    }
    return clear(b, MatchResult({(r, c)}, const {}));
  }

  Iterable<Cell> blastCells(Board b, Special s, int r, int c) sync* {
    switch (s) {
      case Special.lineH:
        for (var x = 0; x < b.cols; x++) {
          yield (r, x);
        }
      case Special.lineV:
        for (var y = 0; y < b.rows; y++) {
          yield (y, c);
        }
      case Special.bomb:
        for (var y = r - 1; y <= r + 1; y++) {
          for (var x = c - 1; x <= c + 1; x++) {
            if (b.inside(y, x)) yield (y, x);
          }
        }
      case Special.colorBomb:
        final color = b.tile(r, c)?.color;
        for (final (t, y, x) in b.allTiles) {
          if (t.color == color) yield (y, x);
        }
      case Special.none:
        break;
    }
  }

  // -------------------------------------------------------------- gravity

  /// How many empty cells must be under a piece before it drops. One is
  /// enough: the blocks still under it are pushed out as it sinks, so
  /// furniture never gets stuck on a block nobody can match.
  static int dropNeed(Piece p) => 1;

  /// Lets blocks and furniture fall into empty cells. Furniture drops as soon
  /// as [dropNeed] cells under it are empty (blocks still under it are
  /// pushed out), and never past the guide line. Returns how many rows each
  /// tile or piece fell, by id; pushed-out blocks go into [crushed].
  Map<int, int> gravity(Board b, {List<Removed>? crushed}) {
    final fell = <int, int>{};
    var moved = true;
    while (moved) {
      moved = false;
      for (var r = b.rows - 2; r >= 0; r--) {
        for (var c = 0; c < b.cols; c++) {
          final t = b.tile(r, c);
          if (t == null) continue;
          // Blocks fall past holes into the first cell under them.
          var to = r + 1;
          while (b.isHole(to, c)) {
            to++;
          }
          if (b.isEmpty(to, c)) {
            b.setTile(to, c, t);
            b.setTile(r, c, null);
            fell[t.id] = (fell[t.id] ?? 0) + (to - r);
            moved = true;
          }
        }
      }
      if (moved) continue; // let blocks settle before furniture moves
      final ps = [...b.pieces]..sort((a, z) => z.bottom.compareTo(a.bottom));
      for (final p in ps) {
        if (p.bottom >= b.collectRow) continue;
        final below = p.bottom + 1;
        var empty = 0;
        var blocked = false;
        for (var c = p.col; c < p.col + p.w; c++) {
          if (b.piece(below, c) != null || b.isHole(below, c)) blocked = true;
          if (b.isEmpty(below, c)) empty++;
        }
        if (blocked || empty < dropNeed(p)) continue;
        for (var c = p.col; c < p.col + p.w; c++) {
          final t = b.tile(below, c);
          if (t != null) {
            crushed?.add(Removed(t, below, c));
            b.setTile(below, c, null);
          }
        }
        b.movePiece(p, p.row + 1);
        fell[p.id] = (fell[p.id] ?? 0) + 1;
        moved = true;
        break;
      }
    }
    return fell;
  }

  /// Fills empty cells reachable from the top with new blocks. New blocks
  /// pass over holes, so cells under a hole fill up too.
  List<Spawned> refill(Board b, int colors) {
    final out = <Spawned>[];
    for (var c = 0; c < b.cols; c++) {
      final empty = <int>[];
      var k = 0;
      while (k < b.rows && (b.isHole(k, c) || b.isEmpty(k, c))) {
        if (!b.isHole(k, c)) empty.add(k);
        k++;
      }
      for (final r in empty) {
        final t = b.newTile(rng.nextInt(colors));
        b.setTile(r, c, t);
        out.add(Spawned(t, r, c, (r - k).toDouble()));
      }
    }
    return out;
  }

  // ------------------------------------------------------------ furniture

  /// Furniture that has reached the guide line.
  List<Piece> collectable(Board b) =>
      b.pieces.where((p) => p.bottom >= b.collectRow).toList();

  /// Takes the furniture off the board. The blocks in the bottom row under
  /// it break as if they were matched: a special block there goes off, and
  /// boxes next to them take a hit.
  ClearResult collect(Board b, Piece p) {
    b.removePiece(p);
    final r = b.rows - 1;
    return clear(b, MatchResult({for (var c = p.col; c < p.col + p.w; c++) (r, c)}, const {}));
  }

  /// Brings a new piece of furniture in at the top. Only the top row of
  /// blocks under it breaks: the piece peeks in with its bottom row and the
  /// rest of it slides onto the board as the blocks under it clear. It
  /// never lands in a column another piece is using. Returns null if there
  /// is no room right now.
  (Piece, List<Removed>)? spawnPiece(Board b, FurnitureKind kind, {Junk? junk}) {
    final info = FurnitureInfo.of(kind);
    final pw = junk?.w ?? info.pw;
    final ph = junk?.h ?? info.ph;
    // Furniture comes down only in columns with no hole anywhere, so a hole
    // in the middle of the board never stops a piece on its way down.
    bool clear(int c, int rows) {
      for (var x = c; x < c + pw; x++) {
        if (!b.clearColumn(x)) return false;
        for (var r = 0; r < rows && r < b.rows; r++) {
          if (b.piece(r, x) != null) return false;
        }
      }
      return true;
    }

    bool freeColumns(int c, {bool skipJunk = false}) => b.pieces.every((p) =>
        (skipJunk && p.isJunk) || c + pw <= p.col || c >= p.col + p.w);
    var options = [
      for (var c = 0; c <= b.cols - pw; c++)
        if (clear(c, ph + 1) && freeColumns(c)) c,
    ];
    // Furniture may come in above an obstacle when there is no other room,
    // so an obstacle never holds up the next piece for long.
    if (options.isEmpty && junk == null) {
      options = [
        for (var c = 0; c <= b.cols - pw; c++)
          if (clear(c, ph + 1) && freeColumns(c, skipJunk: true)) c,
      ];
    }
    if (options.isEmpty) return null;
    final col = options[rng.nextInt(options.length)];
    final removed = <Removed>[];
    for (var c = col; c < col + pw; c++) {
      final t = b.tile(0, c);
      if (t != null) {
        removed.add(Removed(t, 0, c));
        b.setTile(0, c, null);
      }
    }
    // Rows above the board stay hidden until the piece slides down.
    final row = 1 - ph;
    final p = junk == null
        ? Piece(b.nextId++, kind, row, col)
        : Piece.obstacle(b.nextId++, junk, row, col);
    b.addPiece(p);
    return (p, removed);
  }
}
