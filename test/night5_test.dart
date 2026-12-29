import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:cat_moving_center/core/controllers/game_controller.dart';
import 'package:cat_moving_center/core/models/catalog.dart';
import 'package:cat_moving_center/core/models/economy.dart';
import 'package:cat_moving_center/core/models/save_data.dart';
import 'package:cat_moving_center/core/models/stage_data.dart';
import 'package:cat_moving_center/core/services/game_service.dart';
import 'package:cat_moving_center/core/services/storage_service.dart';
import 'package:cat_moving_center/puzzle/controllers/puzzle_controller.dart';
import 'package:cat_moving_center/puzzle/models/board.dart';
import 'package:cat_moving_center/puzzle/models/puzzle_fx.dart';
import 'package:cat_moving_center/puzzle/services/puzzle_service.dart';

import 'puzzle_play_test.dart' show pickMove;

Board fromRows(List<String> rows) {
  final b = Board(rows[0].length, rows.length);
  for (var r = 0; r < rows.length; r++) {
    for (var c = 0; c < rows[r].length; c++) {
      final ch = rows[r][c];
      if (ch != '.') b.setTile(r, c, b.newTile(int.parse(ch)));
    }
  }
  return b;
}

/// Puts a piece with its bottom on the guide line, at column [col].
Piece pieceOnGuide(Board b, FurnitureKind kind, int col) {
  final info = FurnitureInfo.of(kind);
  final row = b.collectRow - info.ph + 1;
  for (var r = row; r < row + info.ph; r++) {
    for (var c = col; c < col + info.pw; c++) {
      b.setTile(r, c, null);
    }
  }
  final p = Piece(b.nextId++, kind, row, col);
  b.addPiece(p);
  return p;
}

void main() {
  group('bottom row under collected furniture', () {
    test('breaks like a match: a special there goes off', () {
      final svc = PuzzleService(random: math.Random(1));
      final b = fromRows([
        '01234',
        '12340',
        '23401',
        '34012',
      ]);
      final p = pieceOnGuide(b, FurnitureKind.plant, 2);
      b.tile(3, 2)!.special = Special.lineH;
      expect(svc.collectable(b), [p]);
      final res = svc.collect(b, p);
      expect(res.blasts.single.special, Special.lineH);
      for (var c = 0; c < 5; c++) {
        expect(b.tile(3, c), isNull, reason: 'the whole bottom row went with the line block');
      }
    });

    test('a box under it takes one hit and keeps its block', () {
      final svc = PuzzleService(random: math.Random(1));
      final b = fromRows([
        '01234',
        '12340',
        '23401',
        '34012',
      ]);
      final p = pieceOnGuide(b, FurnitureKind.cushion, 1);
      b.setCage(3, 1, 2);
      final inside = b.tile(3, 1)!.id;
      final res = svc.collect(b, p);
      expect(b.cage(3, 1), 1);
      expect(b.tile(3, 1)?.id, inside);
      expect(b.tile(3, 2), isNull);
      expect(res.removed.length, 1);
    });
  });

  group('connected blocks burst together', () {
    test('a 1x3 with a 1x2 stuck to it bursts as one, and makes a bomb', () {
      final svc = PuzzleService(random: math.Random(1));
      final b = fromRows([
        '12345',
        '00012',
        '34003',
        '21234',
      ]);
      final m = svc.findMatches(b);
      expect(m.cells, {(1, 0), (1, 1), (1, 2), (2, 2), (2, 3)});
      expect(m.spawns.values.single, Special.bomb);
    });

    test('a T shape bursts as one and makes a bomb', () {
      final svc = PuzzleService(random: math.Random(1));
      final b = fromRows([
        '000',
        '102',
        '304',
      ]);
      final m = svc.findMatches(b);
      expect(m.cells.length, 5);
      expect(m.spawns.values.single, Special.bomb);
      expect(m.spawns.keys.single, (0, 1));
    });

    test('a pair that does not touch the line stays', () {
      final svc = PuzzleService(random: math.Random(1));
      final b = fromRows([
        '0001',
        '1230',
        '2340',
      ]);
      final m = svc.findMatches(b);
      expect(m.cells, {(0, 0), (0, 1), (0, 2)});
      expect(m.spawns, isEmpty);
    });

    test('a straight 4 beats a burst of 5: line block first', () {
      final svc = PuzzleService(random: math.Random(1));
      final b = fromRows([
        '0000',
        '0123',
        '2312',
      ]);
      final m = svc.findMatches(b);
      expect(m.cells.length, 5);
      expect(m.spawns.values.single, Special.lineV);
    });

    test('a straight 5 makes the rainbow block even with more attached', () {
      final svc = PuzzleService(random: math.Random(1));
      final b = fromRows([
        '00000',
        '12031',
        '23412',
      ]);
      final m = svc.findMatches(b);
      expect(m.cells.length, 6);
      expect(m.spawns.values.single, Special.colorBomb);
    });

    test('a special block is never made inside a box', () {
      final svc = PuzzleService(random: math.Random(1));
      final b = fromRows(['0000', '1234', '2341']);
      b.setCage(0, 1, 1);
      b.setCage(0, 2, 1);
      final m = svc.findMatches(b, swapped: {(0, 1)});
      final at = m.spawns.keys.single;
      expect(b.caged(at.$1, at.$2), isFalse);
    });
  });

  group('stage boards', () {
    test('holes at the top early on, then in the middle and lower down', () {
      for (final st in StageDef.all) {
        final l = st.layout;
        final n = st.number;
        expect(l.cols, anyOf(7, 8));
        expect(l.rows, anyOf(8, 9, 10));
        if (n <= 2) expect(l.holes, isEmpty);
        for (final (r, c) in l.holes) {
          // Never in the bottom two rows.
          expect(r, lessThan(l.rows - 2), reason: 'stage $n');
          if (n <= 12) {
            // Stages 1-12: holes only at the top of a column.
            expect(r, lessThanOrEqualTo(2), reason: 'stage $n');
            for (var up = 0; up < r; up++) {
              expect(l.holes.contains((up, c)), isTrue, reason: 'stage $n');
            }
          } else if (n <= 18) {
            expect(r, inInclusiveRange(3, 5), reason: 'stage $n: middle');
          } else {
            expect(r, inInclusiveRange(5, 7), reason: 'stage $n: lower down');
          }
        }
        if (n >= 13) expect(l.holes, isNotEmpty, reason: 'stage $n');
        // 3 hole-free columns side by side for the biggest furniture.
        var window = false;
        for (var c = 0; c + 3 <= l.cols; c++) {
          if (l.clearColumn(c) && l.clearColumn(c + 1) && l.clearColumn(c + 2)) window = true;
        }
        expect(window, isTrue, reason: 'stage $n');
        for (final (r, c, hp) in l.cages) {
          expect(l.holes.contains((r, c)), isFalse, reason: 'stage $n: box in a hole');
          expect(r, lessThan(l.rows - 2), reason: 'stage ${st.number}');
          expect(hp, anyOf(1, 2));
        }
      }
    });

    test('box counts stay; 2-hit boxes grow toward stage 24', () {
      // Base boxes plus one for every 2 hole cells at the top (at least 1).
      const counts = [0, 0, 1, 2, 2, 2, 5, 6, 7, 6, 7, 7, 7, 8, 9, 7, 9, 8, 7, 8, 10, 7, 8, 11];
      for (final st in StageDef.all) {
        expect(st.boxes, counts[st.number - 1], reason: 'stage ${st.number}');
        final want = st.number < 16 ? 0 : (st.boxes * (0.25 + 0.5 * (st.number - 16) / 8)).round();
        expect(st.toughBoxes, want, reason: 'stage ${st.number}');
      }
    });

    test('the same holes and boxes every play; only colours change', () async {
      final game = GameController(runTimers: false, storage: StorageService.memory());
      await game.initialize();
      for (final st in StageDef.all) {
        final a = PuzzleController(game: game, stage: st, random: math.Random(1));
        final z = PuzzleController(game: game, stage: st, random: math.Random(99));
        expect(a.board.cages.toList(), z.board.cages.toList(), reason: 'stage ${st.number}');
        expect(a.board.cages.toList(), st.layout.cages, reason: 'stage ${st.number}');
        expect(a.board.holes, st.layout.holes);
        for (var r = 0; r < a.board.rows; r++) {
          for (var c = 0; c < a.board.cols; c++) {
            expect(a.board.tile(r, c) == null, a.board.isHole(r, c), reason: 'stage ${st.number} $r,$c');
          }
        }
      }
    });

    test('every furniture size and obstacle can come in and get down', () {
      final kinds = FurnitureKindRarity.commons;
      for (final st in StageDef.all) {
        final svc = PuzzleService(random: math.Random(st.number));
        for (final (kind, junk) in [
          for (final k in kinds) (k, null),
          for (final j in Junk.values) (FurnitureKind.plant, j),
        ]) {
          final b = svc.generate(st.layout.cols, st.layout.rows, st.colors, holes: st.layout.holes);
          svc.placeCages(b, st.layout.cages, st.colors);
          final spawned = svc.spawnPiece(b, kind, junk: junk);
          expect(spawned, isNotNull, reason: 'stage ${st.number} $kind $junk');
          final p = spawned!.$1;
          // Keep breaking whatever is right under it.
          var steps = 0;
          while (!svc.collectable(b).contains(p) && steps < 200) {
            steps++;
            svc.gravity(b);
            final below = {
              for (var c = p.col; c < p.col + p.w; c++)
                if (b.tile(p.bottom + 1, c) != null) (p.bottom + 1, c),
            };
            if (below.isNotEmpty) svc.clear(b, MatchResult(below, const {}));
            svc.gravity(b);
            svc.refill(b, st.colors);
          }
          expect(svc.collectable(b), contains(p), reason: 'stage ${st.number} $kind $junk');
        }
      }
    });

    test('blocks fall past a hole in the middle and fill the cells under it', () {
      for (final st in StageDef.all.where((s) => s.number >= 13)) {
        final svc = PuzzleService(random: math.Random(st.number));
        final b = svc.generate(st.layout.cols, st.layout.rows, st.colors, holes: st.layout.holes);
        for (final c in {for (final (_, c) in st.layout.holes) c}) {
          final rows = [for (final (r, x) in st.layout.holes) if (x == c) r];
          final top = rows.reduce(math.min);
          final low = rows.reduce(math.max);
          // Empty the column under its holes; the block over the top hole
          // has to drop past them.
          final over = b.tile(top - 1, c);
          for (var r = low + 1; r < b.rows; r++) {
            b.setTile(r, c, null);
          }
          svc.gravity(b);
          if (over != null) {
            var found = false;
            for (var r = low + 1; r < b.rows; r++) {
              if (b.tile(r, c)?.id == over.id) found = true;
            }
            expect(found, isTrue, reason: 'stage ${st.number} col $c: block stuck over the hole');
          }
          svc.refill(b, st.colors);
        }
        for (var r = 0; r < b.rows; r++) {
          for (var c = 0; c < b.cols; c++) {
            expect(b.tile(r, c) == null, b.isHole(r, c), reason: 'stage ${st.number} $r,$c');
          }
        }
      }
    });
  });

  group('one piece of furniture at a time', () {
    test('the next piece comes only after the last one is moved off', () async {
      final game = GameController(runTimers: false, storage: StorageService.memory());
      await game.initialize();
      for (final stage in [StageDef.all[0], StageDef.all[13]]) {
        final c = PuzzleController(game: game, stage: stage, random: math.Random(2));
        final svc = PuzzleService();
        final rng = math.Random(2);
        var think = 0.0;
        double? movedOffAt;
        var lastCount = 0;
        final gaps = <double>[];
        var lastDropped = 0;
        for (var f = 0; f < 30 * 70 && c.phase != PuzzlePhase.ended; f++) {
          c.tick(1 / 30);
          final onBoard = c.board.pieces.where((p) => !p.isJunk).length;
          expect(onBoard, lessThanOrEqualTo(1), reason: 'stage ${stage.number}');
          final moved = c.collected.length + c.extras.length;
          if (moved > lastCount) {
            lastCount = moved;
            movedOffAt = c.time;
          }
          if (c.dropped > lastDropped) {
            lastDropped = c.dropped;
            if (movedOffAt != null) gaps.add(c.time - movedOffAt);
          }
          if (c.acceptsInput) {
            think += 1 / 30;
            if (think > 0.6) {
              think = 0;
              final m = pickMove(svc, c.board, rng);
              if (m != null) c.trySwap(m.$1, m.$2);
            }
          }
        }
        for (final g in gaps) {
          expect(g, greaterThanOrEqualTo(PuzzleController.nextPieceDelay - 0.05));
        }
      }
    });
  });

  group('냥냥펀치 for gold', () {
    test('5 a day for gold, then diamonds only; a new day starts over', () {
      final svc = GameService(random: math.Random(1));
      final s = SaveData.fresh('2026-12-21')..gold = 10000;
      final punches = s.punches;
      for (var i = 0; i < Economy.punchGoldPerDay; i++) {
        expect(svc.buyPunchWithGold(s, '2026-12-21'), isTrue);
      }
      expect(svc.punchGoldBought(s, '2026-12-21'), 5);
      expect(svc.buyPunchWithGold(s, '2026-12-21'), isFalse);
      expect(s.punches, punches + 5);
      expect(s.gold, 10000 - 5 * Economy.punchGoldPrice);
      // Diamonds still work.
      s.diamonds = Economy.punchPrice;
      expect(svc.buyPunches(s), isTrue);
      // Next day.
      expect(svc.punchGoldBought(s, '2026-12-22'), 0);
      expect(svc.buyPunchWithGold(s, '2026-12-22'), isTrue);
      // Not enough gold.
      s.gold = Economy.punchGoldPrice - 1;
      expect(svc.buyPunchWithGold(s, '2026-12-22'), isFalse);
      // Saved and loaded.
      final back = SaveData.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>);
      expect(back.punchGoldDay, '2026-12-22');
      expect(back.punchGoldToday, 1);
    });
  });
}
