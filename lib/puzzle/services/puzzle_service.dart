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

class ClearResult {
  final List<Removed> removed = [];
  final List<Blast> blasts = [];

  /// Boxes that took a hit but are still standing (for a shake).
  final List<Removed> boxHits = [];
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
  Board generate(int cols, int rows, int colors) {
    final b = Board(cols, rows);
    for (var tries = 0; tries < 50; tries++) {
      for (var r = 0; r < rows; r++) {
        for (var c = 0; c < cols; c++) {
          b.setTile(r, c, b.newTile(_safeColor(b, r, c, colors)));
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
    return ta != null && tc != null && !ta.isBox && !tc.isBox;
  }

  /// Puts [count] boxes with [hp] hits on random blocks in the middle of
  /// the board, keeping at least one move.
  void placeBoxes(Board b, int count, int hp, int colors) {
    if (count <= 0) return;
    final spots = [
      for (var r = 2; r <= b.rows - 3; r++)
        for (var c = 0; c < b.cols; c++)
          if (b.tile(r, c) != null && !b.tile(r, c)!.isBox) (r, c),
    ]..shuffle(rng);
    for (final (r, c) in spots.take(count)) {
      b.setTile(r, c, b.newBox(hp));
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
    if (t == null || t.isBox) return false;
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
    final cells = [
      for (final (t, r, c) in b.allTiles)
        if (!t.isBox) (r, c),
    ];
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

  /// Every line of 3+ on the board. [swapped] cells are preferred as the
  /// place where a special block is made.
  MatchResult findMatches(Board b, {Set<Cell> swapped = const {}}) {
    final runs = <(List<Cell>, bool)>[]; // (cells, horizontal)
    for (var r = 0; r < b.rows; r++) {
      var c = 0;
      while (c < b.cols) {
        final t = b.tile(r, c);
        if (t == null || t.isBox) {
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
        if (t == null || t.isBox) {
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

    // Group runs that share a cell (L and T shapes).
    final group = List.generate(runs.length, (i) => i);
    int find(int i) => group[i] == i ? i : (group[i] = find(group[i]));
    for (var i = 0; i < runs.length; i++) {
      for (var j = i + 1; j < runs.length; j++) {
        if (runs[i].$1.any(runs[j].$1.contains)) group[find(i)] = find(j);
      }
    }
    final groups = <int, List<(List<Cell>, bool)>>{};
    for (var i = 0; i < runs.length; i++) {
      groups.putIfAbsent(find(i), () => []).add(runs[i]);
    }
    for (final g in groups.values) {
      final gc = <Cell>{for (final run in g) ...run.$1};
      cells.addAll(gc);
      final longest = g.reduce((a, b) => a.$1.length >= b.$1.length ? a : b);
      final hasH = g.any((x) => x.$2);
      final hasV = g.any((x) => !x.$2);
      Special make = Special.none;
      if (hasH && hasV) {
        // An L or T shape: a bomb that clears its whole colour.
        make = Special.colorBomb;
      } else if (longest.$1.length >= 5) {
        make = Special.bomb;
      } else if (longest.$1.length == 4) {
        // A horizontal 4 makes a block that clears its column, and the other
        // way round.
        make = longest.$2 ? Special.lineV : Special.lineH;
      }
      if (make == Special.none) continue;
      Cell at = gc.firstWhere(swapped.contains,
          orElse: () => longest.$1[longest.$1.length ~/ 2]);
      if (hasH && hasV && !swapped.contains(at)) {
        // The corner of an L or T.
        final h = g.firstWhere((x) => x.$2).$1;
        final v = g.firstWhere((x) => !x.$2).$1;
        at = h.firstWhere(v.contains, orElse: () => at);
      }
      // Don't turn a special block into another one.
      if (b.tile(at.$1, at.$2)?.special != Special.none) continue;
      spawns[at] = make;
    }
    return MatchResult(cells, spawns);
  }

  /// Removes matched blocks; special blocks that are removed go off and
  /// take more blocks with them. Furniture is never hit, and a block under
  /// furniture breaks only like any other block (matched or blasted).
  /// Boxes next to any cleared block take one hit.
  ClearResult clear(Board b, MatchResult m) {
    final out = ClearResult();
    final queue = [...m.cells];
    final done = <Cell>{};
    final cleared = <Cell>{};
    while (queue.isNotEmpty) {
      final cell = queue.removeLast();
      if (!done.add(cell)) continue;
      final (r, c) = cell;
      final t = b.tile(r, c);
      if (t == null || t.isBox) continue;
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
    // Each box next to a cleared block takes one hit per clear.
    final hit = <Cell>{};
    for (final (r, c) in cleared) {
      for (final n in [(r, c - 1), (r, c + 1), (r + 1, c), (r - 1, c)]) {
        if (b.tile(n.$1, n.$2)?.isBox ?? false) hit.add(n);
      }
    }
    for (final (r, c) in hit) {
      final box = b.tile(r, c)!;
      box.hp--;
      if (box.hp <= 0) {
        out.removed.add(Removed(box, r, c));
        b.setTile(r, c, null);
      } else {
        out.boxHits.add(Removed(box, r, c));
      }
    }
    return out;
  }

  /// 냥냥펀치: breaks the block at ([r], [c]). A special block goes off, a
  /// box takes one hit. Furniture can't be hit. Returns null when there is
  /// nothing to break there.
  ClearResult? punch(Board b, int r, int c) {
    if (b.piece(r, c) != null) return null;
    final t = b.tile(r, c);
    if (t == null) return null;
    if (t.isBox) {
      final out = ClearResult();
      t.hp--;
      if (t.hp <= 0) {
        out.removed.add(Removed(t, r, c));
        b.setTile(r, c, null);
      } else {
        out.boxHits.add(Removed(t, r, c));
      }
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
          if (!t.isBox && t.color == color) yield (y, x);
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
          if (t != null && b.isEmpty(r + 1, c)) {
            b.setTile(r + 1, c, t);
            b.setTile(r, c, null);
            fell[t.id] = (fell[t.id] ?? 0) + 1;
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
          if (b.piece(below, c) != null) blocked = true;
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

  /// Fills empty cells reachable from the top with new blocks.
  List<Spawned> refill(Board b, int colors) {
    final out = <Spawned>[];
    for (var c = 0; c < b.cols; c++) {
      var k = 0;
      while (k < b.rows && b.isEmpty(k, c)) {
        k++;
      }
      for (var r = 0; r < k; r++) {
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

  /// Takes the furniture off the board, together with the row of blocks
  /// under it. Returns the removed blocks.
  List<Removed> collect(Board b, Piece p) {
    b.removePiece(p);
    final out = <Removed>[];
    final r = b.rows - 1;
    for (var c = p.col; c < p.col + p.w; c++) {
      final t = b.tile(r, c);
      if (t != null) {
        out.add(Removed(t, r, c));
        b.setTile(r, c, null);
      }
    }
    return out;
  }

  /// Drops a new piece of furniture in at the top, pushing out the blocks
  /// that were there. It never lands in a column another piece is using.
  /// Returns null if there is no room right now.
  (Piece, List<Removed>)? spawnPiece(Board b, FurnitureKind kind, {Junk? junk}) {
    final info = FurnitureInfo.of(kind);
    final pw = junk?.w ?? info.pw;
    final ph = junk?.h ?? info.ph;
    bool clear(int c, int rows) {
      for (var r = 0; r < rows && r < b.rows; r++) {
        for (var x = c; x < c + pw; x++) {
          if (b.piece(r, x) != null) return false;
        }
      }
      return true;
    }

    bool freeColumns(int c) => b.pieces
        .every((p) => c + pw <= p.col || c >= p.col + p.w);
    var options = [
      for (var c = 0; c <= b.cols - pw; c++)
        if (clear(c, ph + 1) && freeColumns(c)) c,
    ];
    if (options.isEmpty) return null;
    final col = options[rng.nextInt(options.length)];
    final removed = <Removed>[];
    for (var r = 0; r < ph; r++) {
      for (var c = col; c < col + pw; c++) {
        final t = b.tile(r, c);
        if (t != null) {
          removed.add(Removed(t, r, c));
          b.setTile(r, c, null);
        }
      }
    }
    final p = junk == null
        ? Piece(b.nextId++, kind, 0, col)
        : Piece.obstacle(b.nextId++, junk, 0, col);
    b.addPiece(p);
    return (p, removed);
  }
}
