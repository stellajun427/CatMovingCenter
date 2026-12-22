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
import 'package:cat_moving_center/puzzle/models/puzzle_fx.dart';

import 'puzzle_play_test.dart' show play;

void main() {
  group('furniture rarities', () {
    test('8 shapes x 4 rarities = 32 kinds, each with its own name', () {
      expect(FurnitureKind.values.length, 32);
      expect(FurnitureInfo.all.length, 32);
      expect(FurnitureKindRarity.commons.length, 8);
      final names = {for (final k in FurnitureKind.values) FurnitureInfo.of(k).name};
      expect(names.length, 32);
      for (final base in FurnitureKindRarity.commons) {
        expect(base.rarity, Rarity.common);
        for (final r in Rarity.values) {
          final k = base.withRarity(r);
          expect(k.base, base);
          expect(k.rarity, r);
          expect(FurnitureInfo.of(k).pw, FurnitureInfo.of(base).pw);
          expect(FurnitureInfo.of(k).ph, FurnitureInfo.of(base).ph);
        }
      }
      expect(FurnitureKind.sofa.withRarity(Rarity.legend), FurnitureKind.sofaLegend);
      expect(FurnitureKind.catHouseRare.base, FurnitureKind.catHouse);
      expect(Rarity.values.map((r) => r.label).toList(), ['일반', '고급', '희귀', '전설']);
    });

    test('rarer pieces come more often on later stages', () {
      List<int> pct(int n) => [for (final p in Economy.rarityOdds(n)) (p * 1000).round()];
      expect(pct(1), [850, 130, 20, 0]);
      expect(pct(24), [550, 280, 130, 40]);
      for (var n = 1; n <= 24; n++) {
        final o = Economy.rarityOdds(n);
        expect(o.fold<double>(0, (a, b) => a + b), closeTo(1, 1e-9));
        expect(o.every((p) => p >= 0), isTrue);
        if (n <= 6) expect(o[3], 0, reason: 'no legend on stage $n');
        if (n > 1) {
          final prev = Economy.rarityOdds(n - 1);
          expect(o[0], lessThan(prev[0]));
          for (var i = 1; i < 4; i++) {
            expect(o[i], greaterThanOrEqualTo(prev[i]));
          }
        }
      }
      expect(Economy.rarityOdds(7)[3], greaterThan(0));
    });

    test('rolls follow the stage odds', () {
      for (final n in [1, 24]) {
        final rng = math.Random(n);
        final count = {for (final r in Rarity.values) r: 0};
        for (var i = 0; i < 20000; i++) {
          final r = Economy.rollRarity(rng, n);
          count[r] = count[r]! + 1;
        }
        final odds = Economy.rarityOdds(n);
        for (final r in Rarity.values) {
          expect(count[r]! / 20000, closeTo(odds[r.index], 0.015), reason: 'stage $n ${r.label}');
        }
      }
      final rng = math.Random(7);
      for (var i = 0; i < 5000; i++) {
        expect(Economy.rollRarity(rng, 3), isNot(Rarity.legend));
      }
    });

    test('rarer pieces give more per star', () {
      final common = Economy.comfort(FurnitureKind.sofa, 2);
      expect(Economy.comfort(FurnitureKind.sofaFine, 2), closeTo(common * 1.5, 1e-9));
      expect(Economy.comfort(FurnitureKind.sofaRare, 2), closeTo(common * 2, 1e-9));
      expect(Economy.comfort(FurnitureKind.sofaLegend, 2), closeTo(common * 3, 1e-9));
    });

    test('stage lists roll rarities and keep the cat-house limit', () {
      final svc = GameService(random: math.Random(2));
      final seen = <Rarity>{};
      for (var day = 1; day <= 60; day++) {
        final s = SaveData.fresh('2026-12-01');
        svc.refreshOffers(s, 'day-$day');
        for (final st in StageDef.all) {
          final list = s.offers[st.number]!;
          expect(list.length, StageDef.goal);
          expect(list.every((k) => st.pool.contains(k.base)), isTrue);
          if (st.number < 11) {
            expect(list.where((k) => k.base == FurnitureKind.catHouse).length, lessThanOrEqualTo(1));
          }
          seen.addAll(list.map((k) => k.rarity));
        }
      }
      expect(seen, Rarity.values.toSet());
    });

    test('stages added later get a list the same day', () {
      final svc = GameService(random: math.Random(4));
      final s = SaveData.fresh('2026-12-20');
      svc.refreshOffers(s, '2026-12-20');
      for (var n = 13; n <= 24; n++) {
        s.offers.remove(n);
      }
      expect(svc.refreshOffers(s, '2026-12-20'), isTrue);
      for (var n = 13; n <= 24; n++) {
        expect(s.offers[n]?.length, StageDef.goal);
      }
      expect(svc.refreshOffers(s, '2026-12-20'), isFalse);
    });

    test('a legend piece is saved and loaded; old saves load with 32 kinds', () {
      final s = SaveData.fresh('2026-12-20');
      s.counts[FurnitureKind.lampLegend] = 2;
      s.levels[FurnitureKind.lampLegend] = 3;
      final back = SaveData.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>);
      expect(back.counts[FurnitureKind.lampLegend], 2);
      expect(back.levels[FurnitureKind.lampLegend], 3);
      final old = SaveData.fromJson({
        'counts': {'rug': 3},
        'levels': {'rug': 2},
      });
      expect(old.counts[FurnitureKind.rug], 3);
      for (final k in FurnitureKind.values) {
        expect(old.counts[k], isNotNull);
        expect(old.levels[k], greaterThanOrEqualTo(1));
      }
      final svc = GameService(random: math.Random(1));
      expect(svc.starSum(back), greaterThanOrEqualTo(3));
    });
  });

  group('24 stages', () {
    test('24 stages, all 60 seconds, unlock stars keep rising', () {
      expect(StageDef.all.length, 24);
      for (final st in StageDef.all) {
        expect(st.seconds, greaterThanOrEqualTo(StageDef.minSeconds), reason: 'stage ${st.number}');
        expect(st.furniture.length, greaterThanOrEqualTo(StageDef.goal));
      }
      for (var n = 13; n <= 24; n++) {
        expect(StageDef.all[n - 1].seconds, 60);
        expect(Economy.starsToUnlock(n), greaterThan(Economy.starsToUnlock(n - 1)));
      }
      expect(StageDef.all.where((s) => s.hasObstacles).map((s) => s.number).first, 13);
      expect(StageDef.all[11].hasObstacles, isFalse);
    });
  });

  group('obstacles from stage 13', () {
    Future<PuzzleController> idle(int stageNumber) async {
      final game = GameController(runTimers: false, storage: StorageService.memory());
      await game.initialize();
      final c = PuzzleController(game: game, stage: StageDef.all[stageNumber - 1], random: math.Random(9));
      return c;
    }

    test('stage 13 drops 1x1 or 1x2 obstacles, stage 12 never does', () async {
      final c13 = await idle(13);
      var seenJunk = false;
      for (var f = 0; f < 30 * 30 && c13.phase != PuzzlePhase.ended; f++) {
        c13.tick(1 / 30);
        for (final p in c13.board.pieces.where((p) => p.isJunk)) {
          seenJunk = true;
          expect(p.w, 1);
          expect(p.h, anyOf(1, 2));
        }
        expect(c13.board.pieces.where((p) => p.isJunk).length, lessThanOrEqualTo(StageDef.all[12].maxObstacles));
      }
      expect(seenJunk, isTrue);

      final c12 = await idle(12);
      for (var f = 0; f < 30 * 30 && c12.phase != PuzzlePhase.ended; f++) {
        c12.tick(1 / 30);
        expect(c12.board.pieces.any((p) => p.isJunk), isFalse);
      }
    });

    test('clearing an obstacle gives no furniture, only bonus gold', () async {
      var junkSeen = 0;
      for (var seed = 0; seed < 6; seed++) {
        final (c, game) = await play(12, seed);
        junkSeen += c.junkCleared;
        expect(c.junkGold, inInclusiveRange(20 * c.junkCleared, 40 * c.junkCleared));
        final total = FurnitureKind.values.fold<int>(0, (n, k) => n + game.owned(k));
        final kept = c.result == PuzzleResult.cleared ? c.collected.length + c.extras.length : 0;
        expect(total, 2 + kept, reason: 'seed $seed');
        expect(c.collected.length, lessThanOrEqualTo(StageDef.goal));
      }
      expect(junkSeen, greaterThanOrEqualTo(1));
    });
  });
}
