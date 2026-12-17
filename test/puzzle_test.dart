import 'package:flutter_test/flutter_test.dart';
import 'dart:math' as math;
import 'package:cat_moving_center/core/models/catalog.dart';
import 'package:cat_moving_center/puzzle/models/board.dart';
import 'package:cat_moving_center/puzzle/services/puzzle_service.dart';

void check(bool ok, String what) => expect(ok, isTrue, reason: what);

Board fromRows(List<String> rows) {
  final b = Board(rows[0].length, rows.length);
  for (var r = 0; r < rows.length; r++) {
    for (var c = 0; c < rows[r].length; c++) {
      final ch = rows[r][c];
      if (ch == '#') {
        b.setTile(r, c, b.newBox(1));
      } else if (ch == '%') {
        b.setTile(r, c, b.newBox(2));
      } else if (ch != '.') {
        b.setTile(r, c, b.newTile(int.parse(ch)));
      }
    }
  }
  return b;
}

void main() {
  test('match-3 engine rules', () {
  final svc = PuzzleService(random: math.Random(7));
  final g = svc.generate(7, 9, 5);
  check(svc.findMatches(g).isEmpty, 'generated board has no matches');
  check(svc.hasMove(g), 'generated board has a move');

  // Simple horizontal match.
  final b = fromRows(['0120', '3303', '1214']);
  check(svc.swapMakesMatch(b, (1, 2), (1, 3)), 'swap makes match');
  check(!svc.swapMakesMatch(b, (0, 0), (0, 1)), 'bad swap rejected');
  svc.swap(b, (1, 2), (1, 3));
  final m = svc.findMatches(b, swapped: {(1, 2), (1, 3)});
  check(m.cells.length == 3 && m.spawns.isEmpty, 'three cells');
  svc.clear(b, m);
  svc.gravity(b);
  // print(b.dump());
  check(b.tile(1, 0) != null && b.isEmpty(0, 0), 'gravity drops column 0');
  final sp = svc.refill(b, 5);
  check(sp.length == 3, 'refill 3 (${sp.length})');

  // 4 in a row makes a line block.
  final b4 = fromRows(['0010', '1201', '2232']);
  svc.swap(b4, (0, 2), (1, 2));
  final m4 = svc.findMatches(b4, swapped: {(0, 2), (1, 2)});
  check(m4.spawns.values.single == Special.lineV, 'four makes lineV at swap');
  svc.clear(b4, m4);
  check(b4.tile(0, 2)?.special == Special.lineV, 'special stays');

  // Furniture: 2x1 cushion falls when both cells under it clear, stops at
  // the guide line and is collected with the bottom row.
  final bf = fromRows([
    '0000', // row0 replaced by piece
    '1234',
    '2341',
    '3412',
    '4123',
  ]);
  final (p, rem) = svc.spawnPiece(bf, FurnitureKind.cushion)!;
  check(rem.length == 2 && p.row == 0, 'piece pushes out two blocks');
  // Clear the cells under the piece in rows 1..3.
  for (var r = 1; r <= 3; r++) {
    for (var c = p.col; c < p.col + p.w; c++) {
      bf.setTile(r, c, null);
    }
  }
  svc.gravity(bf);
  // print(bf.dump());
  check(p.bottom == bf.collectRow, 'piece stops on the guide line (${p.bottom})');
  check(svc.collectable(bf).single == p, 'collectable');
  final under = svc.collect(bf, p);
  check(under.length == 2 && bf.pieces.isEmpty, 'collected with bottom row');
  svc.gravity(bf);
  svc.refill(bf, 5);
  check(bf.allTiles.length == 20, 'board full again');

  // A piece with one hole under it sinks and pushes out the other block.
  final bh = fromRows(['000', '111', '222', '333']);
  final (ph, _) = svc.spawnPiece(bh, FurnitureKind.cushion)!;
  bh.setTile(1, ph.col, null);
  final crushed = <Removed>[];
  svc.gravity(bh, crushed: crushed);
  check(ph.row == 1 && crushed.length == 1, 'piece sinks into one hole');

  // A piece sitting fully on blocks stays put.
  final bs = fromRows(['000', '111', '222', '333']);
  final (ps, _) = svc.spawnPiece(bs, FurnitureKind.cushion)!;
  svc.gravity(bs);
  check(ps.row == 0, 'piece rests on blocks');

  // Line blast skips furniture.
  final bl = fromRows(['0123', '1230', '2301', '3012']);
  final (pl, _) = svc.spawnPiece(bl, FurnitureKind.plant)!;
  bl.tile(1, pl.col)!.special = Special.lineV;
  final res = svc.clear(bl, MatchResult({(1, pl.col)}, {}));
  check(bl.pieces.contains(pl) && res.removed.length == 3, 'blast keeps furniture');

  // Random play: lots of swaps keep the board consistent.
  final rp = svc.generate(7, 9, 5);
  var collected = 0;
  final kinds = FurnitureKind.values;
  var spawned = 0;
  for (var step = 0; step < 3000; step++) {
    if (rp.pieces.length < 2 && step % 7 == 0) {
      if (svc.spawnPiece(rp, kinds[spawned % kinds.length]) != null) spawned++;
    }
    final mv = svc.findMove(rp);
    if (mv == null) {
      svc.shuffle(rp, 5);
      continue;
    }
    svc.swap(rp, mv.$1, mv.$2);
    var sw = {mv.$1, mv.$2};
    while (true) {
      final mm = svc.findMatches(rp, swapped: sw);
      sw = {};
      if (!mm.isEmpty) {
        svc.clear(rp, mm);
      } else {
        final cs = svc.collectable(rp);
        if (cs.isEmpty) break;
        for (final c in cs) {
          svc.collect(rp, c);
          collected++;
        }
      }
      svc.gravity(rp);
      svc.refill(rp, 5);
    }
    // Every cell is filled except holes under furniture.
    for (var r = 0; r < rp.rows; r++) {
      for (var c = 0; c < rp.cols; c++) {
        if (rp.isEmpty(r, c)) {
          var capped = false;
          for (var y = r - 1; y >= 0; y--) {
            if (rp.piece(y, c) != null) capped = true;
          }
          if (!capped) throw StateError('hole at $r,$c\n${rp.dump()}');
        }
      }
    }
  }
  // print('random play: spawned $spawned, collected $collected');
  check(collected > 20, 'furniture gets collected in random play');
  });

  /// A plant standing at the top of column 2.
  Piece plantAt(Board b) {
    b.setTile(0, 2, null);
    final p = Piece(b.nextId++, FurnitureKind.plant, 0, 2);
    b.addPiece(p);
    return p;
  }

  test('a match next to furniture leaves the blocks under it alone', () {
    final svc = PuzzleService(random: math.Random(1));
    final b = fromRows([
      '01234',
      '14340',
      '24401',
      '34012',
    ]);
    plantAt(b);
    final under = [for (var r = 1; r <= 3; r++) b.tile(r, 2)!.id];
    final m = svc.findMatches(b);
    expect(m.cells, {(1, 1), (2, 1), (3, 1)});
    svc.clear(b, m);
    for (var r = 1; r <= 3; r++) {
      expect(b.tile(r, 2)?.id, under[r - 1], reason: 'block under the plant at row $r stays');
    }
  });

  test('a block under furniture breaks when it is matched itself', () {
    final svc = PuzzleService(random: math.Random(1));
    final b = fromRows([
      '01234',
      '12340',
      '44401',
      '34012',
    ]);
    final p = plantAt(b);
    final m = svc.findMatches(b);
    expect(m.cells, {(2, 0), (2, 1), (2, 2)});
    svc.clear(b, m);
    expect(b.tile(2, 2), isNull);
    // One hole under the plant is enough for it to drop.
    svc.gravity(b);
    expect(p.row, 1);
  });

  test('an L or T shape makes a bomb that clears its whole colour', () {
    final svc = PuzzleService(random: math.Random(2));
    final b = fromRows([
      '0120',
      '0231',
      '0003',
      '1213',
    ]);
    final m = svc.findMatches(b);
    expect(m.spawns.values.single, Special.colorBomb);
    svc.clear(b, m);
    final at = m.spawns.keys.single;
    final bomb = b.tile(at.$1, at.$2)!;
    expect(bomb.special, Special.colorBomb);
    expect(bomb.color, 0);
    // The colour-0 block left over in the top right goes when the bomb does.
    expect(b.tile(0, 3)?.color, 0);
    final res = svc.clear(b, MatchResult({at}, {}));
    expect(res.blasts.single.special, Special.colorBomb);
    for (final (t, _, _) in b.allTiles) {
      expect(t.color, isNot(0));
    }
  });

  test('five in a row still makes a 3x3 bomb and four a line', () {
    final svc = PuzzleService(random: math.Random(2));
    final b5 = fromRows(['00000', '12341', '23412']);
    expect(svc.findMatches(b5).spawns.values.single, Special.bomb);
    final b4 = fromRows(['0000', '1234', '2341']);
    expect(svc.findMatches(b4).spawns.values.single, Special.lineV);
  });

  test('bombs never break furniture', () {
    final svc = PuzzleService(random: math.Random(4));
    final b = fromRows(['0123', '1230', '2301', '3012']);
    final (p, _) = svc.spawnPiece(b, FurnitureKind.plant)!;
    b.tile(1, p.col)!.special = Special.bomb;
    svc.clear(b, MatchResult({(1, p.col)}, {}));
    expect(b.pieces, contains(p));
    final c = fromRows(['0123', '1230', '2301', '3012']);
    final (q, _) = svc.spawnPiece(c, FurnitureKind.plant)!;
    c.tile(1, q.col)!.special = Special.colorBomb;
    svc.clear(c, MatchResult({(1, q.col)}, {}));
    expect(c.pieces, contains(q));
  });

  test('boxes break only from matches next to them', () {
    final svc = PuzzleService(random: math.Random(5));
    final b = fromRows([
      '12341',
      '0#034',
      '23412',
    ]);
    // Boxes cannot be swapped or matched.
    expect(svc.canSwapCells(b, (1, 0), (1, 1)), isFalse);
    expect(svc.matchAt(b, 1, 1), isFalse);
    // Clearing the blocks on either side counts as one hit.
    final m = MatchResult({(1, 0), (1, 2)}, {});
    final res = svc.clear(b, m);
    expect(b.tile(1, 1), isNull, reason: 'a 1-hit box breaks');
    expect(res.removed.any((r) => r.tile.isBox), isTrue);

    final tough = fromRows([
      '12341',
      '2%234',
      '23412',
    ]);
    final r1 = svc.clear(tough, MatchResult({(0, 1)}, {}));
    expect(tough.tile(1, 1)?.hp, 1, reason: 'a 2-hit box takes one hit');
    expect(r1.boxHits.single.tile.isBox, isTrue);
    // Two cleared neighbours in one clear still count as one hit.
    tough.setTile(0, 1, tough.newTile(3));
    svc.clear(tough, MatchResult({(1, 0), (1, 2)}, {}));
    expect(tough.tile(1, 1), isNull);

    // Blasts do not hit boxes directly.
    final far = fromRows(['12341', '23#12', '34123', '41234']);
    far.tile(3, 0)!.special = Special.lineH;
    svc.clear(far, MatchResult({(3, 0)}, {}));
    expect(far.tile(1, 2)?.isBox, isTrue);
  });

  test('boxes fall with gravity and new boards keep a move', () {
    final svc = PuzzleService(random: math.Random(6));
    final b = fromRows(['#12', '.34', '.21']);
    svc.gravity(b);
    expect(b.tile(2, 0)?.isBox, isTrue);
    final g = svc.generate(7, 9, 5);
    svc.placeBoxes(g, 6, 2, 5);
    expect(g.allTiles.where((x) => x.$1.isBox).length, 6);
    expect(svc.hasMove(g), isTrue);
    expect(svc.findMatches(g).isEmpty, isTrue);
  });
}
