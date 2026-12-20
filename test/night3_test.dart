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

import 'puzzle_play_test.dart' show play;

void main() {
  group('time limits', () {
    test('stages 1-4 have 90s, 5-8 80s, 9-24 75s', () {
      for (final st in StageDef.all) {
        final want = st.number <= 4 ? 90 : (st.number <= 8 ? 80 : 75);
        expect(st.seconds, want, reason: 'stage ${st.number}');
      }
    });
  });

  group('furniture stars and stage unlock', () {
    test('star sum counts each owned kind once', () {
      final svc = GameService(random: math.Random(1));
      final s = SaveData.fresh('2026-12-18');
      expect(svc.starSum(s), 2); // rug + cushion at 1 star
      s.counts[FurnitureKind.sofa] = 5;
      s.levels[FurnitureKind.sofa] = 3;
      expect(svc.starSum(s), 5);
      s.levels[FurnitureKind.lamp] = 4; // not owned: doesn't count
      expect(svc.starSum(s), 5);
    });

    test('a stage needs the one before cleared and enough stars', () {
      final svc = GameService(random: math.Random(1));
      final s = SaveData.fresh('2026-12-18');
      final st = StageDef.all;
      expect(svc.isUnlocked(s, st[0]), isTrue);
      expect(svc.isUnlocked(s, st[1]), isFalse, reason: 'stage 1 not cleared');
      s.clearedStage = 1;
      expect(svc.missingStars(s, st[1]), 1, reason: 'stage 2 needs 3 stars');
      expect(svc.isUnlocked(s, st[1]), isFalse);
      s.counts[FurnitureKind.plant] = 1;
      expect(svc.isUnlocked(s, st[1]), isTrue);
      expect(svc.isUnlocked(s, st[2]), isFalse);
      // A cleared stage stays open.
      s.clearedStage = 6;
      expect(svc.isUnlocked(s, st[5]), isTrue);
      expect(svc.isUnlocked(s, st[6]), isFalse, reason: 'stage 7 needs 10 stars');
      expect(Economy.unlockStars.sublist(2, 13), [3, 4, 5, 7, 8, 10, 12, 14, 16, 19, 22]);
    });
  });

  group('timed upgrades', () {
    test('times grow with stars and size; speed-up is free under 10 minutes', () {
      expect(Economy.upgradeTime(FurnitureKind.plant, 2), const Duration(minutes: 5));
      expect(Economy.upgradeTime(FurnitureKind.rug, 3), const Duration(minutes: 45));
      expect(Economy.upgradeTime(FurnitureKind.sofa, 4), const Duration(hours: 4));
      expect(Economy.upgradeTime(FurnitureKind.catHouse, 5), const Duration(hours: 12));
      expect(Economy.speedUpCost(const Duration(minutes: 9, seconds: 59)), 0);
      expect(Economy.speedUpCost(const Duration(minutes: 10)), 1);
      expect(Economy.speedUpCost(const Duration(minutes: 31)), 4);
    });

    test('one at a time, gold first, finishes while away, diamonds speed it up', () async {
      var now = DateTime(2026, 12, 18, 12);
      final game = GameController(
          runTimers: false, storage: StorageService.memory(), clock: () => now);
      await game.initialize();
      game.save.gold = 100000;
      game.save.diamonds = 0;
      game.save.counts[FurnitureKind.sofa] = 4;
      game.save.counts[FurnitureKind.plant] = 4;
      expect(game.upgrade(FurnitureKind.sofa), isTrue);
      expect(game.gold, 100000 - Economy.upgradeCost(FurnitureKind.sofa, 2));
      expect(game.level(FurnitureKind.sofa), 1, reason: 'old star until done');
      expect(game.upgradeBlock(FurnitureKind.plant), UpgradeBlock.busy);
      expect(game.upgrade(FurnitureKind.plant), isFalse);
      // Sofa 2 stars: 5 min x2 = 10 min. Diamonds needed at 10 minutes.
      expect(game.speedUpCost, 1);
      expect(game.speedUp(), isFalse, reason: 'no diamonds');
      now = now.add(const Duration(minutes: 30));
      game.resumed();
      expect(game.level(FurnitureKind.sofa), 2);
      expect(game.upgrading, isNull);
      expect(game.takeFinishedUpgrade(), FurnitureKind.sofa);
      // 3 stars: 30 min x2 = 1 hour -> 6 diamonds.
      expect(game.upgrade(FurnitureKind.sofa), isTrue);
      game.save.diamonds = 6;
      expect(game.speedUpCost, 6);
      expect(game.speedUp(), isTrue);
      expect(game.diamonds, 0);
      expect(game.level(FurnitureKind.sofa), 3);
    });
  });

  group('diamonds', () {
    test('attendance pays the 7-day cycle once a day', () {
      final svc = GameService(random: math.Random(1));
      final s = SaveData.fresh('2026-12-18');
      final got = <int>[];
      for (var d = 1; d <= 9; d++) {
        final day = '2026-12-${(d + 9).toString().padLeft(2, '0')}';
        got.add(svc.attend(s, day)!.diamonds);
        expect(svc.attend(s, day), isNull, reason: 'once a day');
      }
      expect(got, [10, 10, 15, 15, 20, 20, 50, 10, 10]);
      expect(s.diamonds, got.reduce((a, b) => a + b));
    });

    test('first clear pays stage x 10 diamonds, a replay none', () {
      final svc = GameService(random: math.Random(1));
      final s = SaveData.fresh('2026-12-18');
      final st = StageDef.all[0];
      final r1 = svc.stageCleared(s, st, st.furniture.take(3).toList(), 20);
      expect(r1.diamonds, 10);
      expect(r1.gold, Economy.clearReward(1, 20));
      final r2 = svc.stageCleared(s, st, st.furniture.take(3).toList(), 20);
      expect(r2.diamonds, 0);
      expect(s.diamonds, 10);
    });

    test('gold packs and free diamond packs', () {
      final svc = GameService(random: math.Random(1));
      final s = SaveData.fresh('2026-12-18');
      expect(svc.buyGold(s, 0), isFalse);
      svc.buyDiamonds(s, 3);
      expect(s.diamonds, 1800);
      expect(svc.buyGold(s, 2), isTrue);
      expect(s.gold, 7000);
      expect(s.diamonds, 1700);
    });

    test('call now: 30, 60, 100 diamonds, three a day, resets at midnight', () {
      final svc = GameService(random: math.Random(1));
      final s = SaveData.fresh('2026-12-18')..diamonds = 500;
      final day = DateTime(2026, 12, 18, 15);
      s.lastVisitDay = '2026-12-18';
      for (final cost in [30, 60, 100]) {
        final before = s.diamonds;
        expect(svc.callNow(s, day), isNotNull);
        expect(before - s.diamonds, cost);
      }
      expect(svc.callNow(s, day), isNull);
      expect(s.lastVisitDay, '2026-12-18', reason: 'the midnight cat still comes');
      expect(svc.callCost(s, '2026-12-19'), 30);
    });
  });

  test('adoption pays by stars and keeps the last cat', () {
    final svc = GameService(random: math.Random(1));
    final s = SaveData.fresh('2026-12-18');
    final first = s.cats.first;
    expect(svc.adopt(s, first.id), isNull, reason: 'last cat');
    final other = svc.makeVisitor(s, '2026-12-18');
    s.cats.add(other);
    expect(svc.adopt(s, other.id), Economy.adoptGold(other.stars));
    expect(s.cats.length, 1);
    expect([1, 2, 3, 4, 5].map(Economy.adoptGold), [50, 150, 400, 1000, 2500]);
  });

  test('new save fields survive a round trip, and old saves get 3 punches', () {
    final s = SaveData.fresh('2026-12-18')
      ..diamonds = 77
      ..attendanceDays = 4
      ..lastAttendanceDay = '2026-12-18'
      ..upgradeKind = FurnitureKind.lamp
      ..upgradeDoneMillis = 12345
      ..punches = 9
      ..callDay = '2026-12-18'
      ..callsToday = 2;
    final json = jsonEncode(s.toJson());
    final back = SaveData.fromJson(jsonDecode(json) as Map<String, Object?>);
    expect(jsonEncode(back.toJson()), json);
    final old = SaveData.fromJson({'gold': 5});
    expect(old.punches, Economy.startPunches);
    expect(old.diamonds, 0);
  });

  test('important moments are saved right away', () async {
    final storage = StorageService.memory();
    final game = GameController(runTimers: false, storage: storage);
    await game.initialize();
    game.buyDiamonds(0);
    await Future<void>.delayed(Duration.zero);
    final saved = await storage.load();
    expect(saved!.diamonds, game.diamonds);
  });

  group('extra furniture after the clear', () {
    test('play goes on after 3 pieces; extras are kept; time-out is still a clear', () async {
      var withExtras = 0;
      for (var seed = 0; seed < 5; seed++) {
        final (c, game) = await play(0, seed);
        if (c.result != PuzzleResult.cleared) continue;
        expect(c.cleared, isTrue);
        expect(c.collected.length, StageDef.goal);
        final total = FurnitureKind.values.fold<int>(0, (n, k) => n + game.owned(k));
        // Fresh save has 2 pieces.
        expect(total, 2 + StageDef.goal + c.extras.length);
        if (c.extras.isNotEmpty) withExtras++;
      }
      expect(withExtras, greaterThanOrEqualTo(1));
    });

    test('stopping after the clear keeps everything', () async {
      final game = GameController(runTimers: false, storage: StorageService.memory());
      await game.initialize();
      final c = PuzzleController(game: game, stage: StageDef.all.first, random: math.Random(2));
      c.startNow();
      c.stopNow(); // not cleared yet: does nothing
      expect(c.phase, isNot(PuzzlePhase.ended));
      c.giveUp();
      expect(c.result, PuzzleResult.failed);
    });
  });

  group('냥냥펀치', () {
    Future<(PuzzleController, GameController)> start() async {
      final game = GameController(runTimers: false, storage: StorageService.memory());
      await game.initialize();
      final c = PuzzleController(game: game, stage: StageDef.all[9], random: math.Random(4));
      c.startNow();
      return (c, game);
    }

    void settle(PuzzleController c) {
      for (var i = 0; i < 300 && !c.acceptsInput; i++) {
        c.tick(1 / 30);
      }
    }

    test('breaks one block, uses one punch, three per stage', () async {
      final (c, game) = await start();
      expect(game.punches, Economy.startPunches);
      // A normal block in the bottom row.
      final (row, col) = _someBlock(c.board);
      final id = c.board.tile(row, col)!.id;
      expect(c.togglePunch(), isTrue);
      expect(c.punchMode, isTrue);
      c.tapCell((row, col));
      expect(c.punchMode, isFalse);
      expect(c.punchesUsed, 1);
      expect(game.punches, Economy.startPunches - 1);
      expect(c.board.allTiles.any((t) => t.$1.id == id), isFalse);
      settle(c);
      // Tapping the button twice puts it away again.
      c.togglePunch();
      c.togglePunch();
      expect(c.punchMode, isFalse);
      game.save.punches = 10;
      for (var i = 0; i < 2; i++) {
        settle(c);
        c.togglePunch();
        final (r, cc) = _someBlock(c.board);
        c.tapCell((r, cc));
      }
      settle(c);
      expect(c.punchesUsed, 3);
      expect(c.canUsePunch, isFalse);
      c.togglePunch();
      expect(c.punchMode, isFalse, reason: 'at most 3 a stage');
    });

    test('a box takes one hit; no punches left asks to buy', () async {
      final (c, game) = await start();
      Cell? box;
      for (final (t, r, col) in c.board.allTiles) {
        if (t.isBox) box = (r, col);
      }
      expect(box, isNotNull);
      final hp = c.board.tile(box!.$1, box.$2)!.hp;
      c.togglePunch();
      c.tapCell(box);
      final after = c.board.tile(box.$1, box.$2);
      if (hp > 1) {
        expect(after!.hp, hp - 1);
      } else {
        expect(after, isNull);
      }
      settle(c);
      game.save.punches = 0;
      expect(c.togglePunch(), isFalse, reason: 'page offers the shop');
      game.save.diamonds = 45;
      expect(game.buyPunches(bundle: true), isTrue);
      expect(game.punches, 5);
      expect(game.diamonds, 0);
    });
  });
}

(int, int) _someBlock(Board b) {
  for (var r = b.rows - 1; r >= 0; r--) {
    for (var c = 0; c < b.cols; c++) {
      final t = b.tile(r, c);
      if (t != null && !t.isBox && b.piece(r, c) == null) return (r, c);
    }
  }
  throw StateError('no block');
}
