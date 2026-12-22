import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:cat_moving_center/core/controllers/game_controller.dart';
import 'package:cat_moving_center/core/models/cat_coat.dart';
import 'package:cat_moving_center/core/models/cat_skill.dart';
import 'package:cat_moving_center/core/models/catalog.dart';
import 'package:cat_moving_center/core/models/economy.dart';
import 'package:cat_moving_center/core/models/missions.dart';
import 'package:cat_moving_center/core/models/save_data.dart';
import 'package:cat_moving_center/core/models/stage_data.dart';
import 'package:cat_moving_center/core/services/game_service.dart';
import 'package:cat_moving_center/core/services/storage_service.dart';
import 'package:cat_moving_center/painters/cat_look.dart';
import 'package:cat_moving_center/puzzle/controllers/puzzle_controller.dart';
import 'package:cat_moving_center/puzzle/models/board.dart';

OwnedCat cat(SaveData s, int stars, CatSkill skill, {bool inHouse = true, int house = 0}) {
  final c = OwnedCat(
    id: s.nextCatId++,
    name: '테스트${s.nextCatId}',
    breed: CatBreed.values.first,
    stars: stars,
    goldGain: 5,
    inHouse: inHouse,
    house: house,
    arrivedOn: '2026-12-22',
    skill: skill,
  );
  s.cats.add(c);
  return c;
}

SaveData bare() {
  final s = SaveData.fresh('2026-12-22');
  s.cats.clear();
  return s;
}

void main() {
  group('cat skills', () {
    test('pools follow the stars', () {
      expect(CatSkillInfo.poolFor(1).toSet(), {CatSkill.time, CatSkill.gold});
      expect(CatSkillInfo.poolFor(2).toSet(), {CatSkill.time, CatSkill.gold});
      expect(CatSkillInfo.poolFor(3).toSet(), {CatSkill.time, CatSkill.gold, CatSkill.goodFurniture});
      expect(CatSkillInfo.poolFor(4).toSet(),
          {CatSkill.time, CatSkill.gold, CatSkill.goodFurniture, CatSkill.highCat});
      expect(CatSkillInfo.poolFor(5).toSet(), CatSkill.values.toSet());
      final rng = math.Random(4);
      for (var stars = 1; stars <= 5; stars++) {
        for (var i = 0; i < 300; i++) {
          final k = CatSkillInfo.roll(rng, stars);
          expect(k.minStars, lessThanOrEqualTo(stars), reason: '$k at $stars★');
        }
      }
    });

    test('values grow with the stars', () {
      expect([for (var s = 1; s <= 5; s++) CatSkill.time.value(s)], [2, 3, 5, 7, 10]);
      expect([for (var s = 1; s <= 5; s++) CatSkill.gold.value(s)], [5, 10, 15, 20, 30]);
      expect([for (var s = 3; s <= 5; s++) CatSkill.goodFurniture.value(s)], [2, 4, 7]);
      expect([for (var s = 4; s <= 5; s++) CatSkill.highCat.value(s)], [3, 5]);
      expect(CatSkill.startRainbow.value(5), 1);
    });

    test('only cats in a house count, from every house, and they stack', () {
      final s = bare();
      s.houses.add(HouseSave());
      cat(s, 5, CatSkill.time);
      cat(s, 2, CatSkill.time, house: 1);
      cat(s, 5, CatSkill.time, inHouse: false);
      cat(s, 5, CatSkill.startBomb);
      final b = GameService(random: math.Random(1)).skillBonus(s);
      expect(b.seconds, 13);
      expect(b.startBomb, 1);
      expect(b.lines, isNotEmpty);
    });

    test('gold skill raises the clear reward', () {
      final svc = GameService(random: math.Random(1));
      final a = bare()..gold = 0;
      final b = bare()..gold = 0;
      cat(b, 5, CatSkill.gold);
      final st = StageDef.all[3];
      final ra = svc.stageCleared(a, st, const [], 30);
      final rb = svc.stageCleared(b, st, const [], 30);
      expect(rb.gold, (ra.gold * 1.3).round());
    });

    test('odds shift keeps the floor and leaves empty entries empty', () {
      final base = [0.6, 0.3, 0.1, 0.0];
      final o = Economy.shiftOdds(base, 7);
      expect(o.reduce((a, b) => a + b), closeTo(1, 1e-9));
      expect(o[0], closeTo(0.53, 1e-9));
      expect(o[3], 0);
      expect(o[1] / o[2], closeTo(3, 1e-9));
      final floor = Economy.shiftOdds([0.22, 0.5, 0.28], 10);
      expect(floor[0], closeTo(Economy.skillFloor, 1e-9));
      final stars = Economy.starOdds(0, bonus: 5);
      final plain = Economy.starOdds(0);
      expect(stars[1], lessThan(plain[1]));
      expect(stars.skip(1).reduce((a, b) => a + b), closeTo(1, 1e-9));
    });

    test('house cats add time and start bombs to a stage', () async {
      final game = GameController(runTimers: false, storage: StorageService.memory());
      await game.initialize();
      final s = game.save;
      for (final c in s.cats) {
        c.inHouse = false;
      }
      cat(s, 5, CatSkill.time);
      cat(s, 5, CatSkill.startRainbow);
      cat(s, 5, CatSkill.startBomb);
      final st = StageDef.all[5];
      final p = PuzzleController(game: game, stage: st, random: math.Random(3));
      expect(p.timeLeft, st.seconds + 10);
      var rainbow = 0, bomb = 0;
      for (var r = 0; r < PuzzleController.rows; r++) {
        for (var c = 0; c < PuzzleController.cols; c++) {
          final t = p.board.tile(r, c);
          if (t?.special == Special.colorBomb) rainbow++;
          if (t?.special == Special.bomb) bomb++;
        }
      }
      expect(rainbow, 1);
      expect(bomb, 1);
    });

    test('old cats get a skill once on load', () async {
      final s = SaveData.fresh('2026-12-20');
      final json = s.toJson();
      for (final c in (json['cats'] as List)) {
        (c as Map).remove('skill');
      }
      final back = SaveData.fromJson(jsonDecode(jsonEncode(json)) as Map<String, Object?>);
      expect(back.cats.every((c) => c.skill == null), isTrue);
      final svc = GameService(random: math.Random(2));
      expect(svc.ensureSkills(back), isTrue);
      final first = back.cats.map((c) => c.skill).toList();
      expect(first.every((k) => k != null), isTrue);
      expect(svc.ensureSkills(back), isFalse);
      expect(back.cats.map((c) => c.skill).toList(), first);
    });
  });

  group('coats', () {
    test('no fantasy patterns below 3 stars, and keys round trip', () {
      final rng = math.Random(6);
      final seen = <CoatPattern>{};
      for (var stars = 1; stars <= 5; stars++) {
        for (var i = 0; i < 400; i++) {
          final c = CatCoat.roll(rng, stars);
          if (stars < 3) expect(c.pattern.fantasy, isFalse);
          expect(CatCoat.fromKey(c.key), c);
          seen.add(c.pattern);
        }
      }
      expect(seen.length, CoatPattern.values.length);
    });

    test('visitors get a coat and old cats keep their look', () {
      final svc = GameService(random: math.Random(8));
      final s = SaveData.fresh('2026-12-22');
      final old = s.cats.first;
      expect(old.coat, isNull);
      expect(CatLook.ofCat(old).fur, CatLook.of(old.breed).fur);
      final v = svc.makeVisitor(s, '2026-12-23');
      expect(v.coat, isNotNull);
      expect(v.coatLabel, v.coat!.label);
      final json = jsonEncode(v.toJson());
      final back = OwnedCat.fromJson(jsonDecode(json) as Map<String, Object?>);
      expect(back.coat, v.coat);
      expect(back.skill, v.skill);
      for (final p in CoatPattern.values) {
        for (final pal in CoatPalette.values) {
          expect(CatLook.forCoat(CatCoat(p, pal)).pattern, p);
        }
      }
    });
  });

  group('houses', () {
    test('a new house opens after the third upgrade, up to three', () {
      final svc = GameService(random: math.Random(1));
      final s = SaveData.fresh('2026-12-22')..gold = 1 << 30;
      expect(s.houses.length, 1);
      final paid = <int>[];
      for (var i = 0; i < 9; i++) {
        final before = s.gold;
        s.currentHouse = s.houses.length - 1;
        expect(svc.expandHouse(s), isTrue, reason: 'upgrade $i');
        paid.add(before - s.gold);
      }
      expect(paid, [for (final h in Economy.houseCosts) ...h]);
      expect(s.houses.length, Economy.maxHouses);
      s.currentHouse = 2;
      expect(svc.expandHouse(s), isFalse);
      expect(svc.nextHouseCost(s), isNull);
      for (var h = 1; h < 3; h++) {
        expect(Economy.houseCost(h, 2), greaterThan(Economy.houseCost(h - 1, Economy.maxHouseLevel)));
      }
    });

    test('cats per house, visitors find a free house, idle gold adds up', () {
      final svc = GameService(random: math.Random(1));
      final s = bare();
      s.houses.add(HouseSave());
      for (var i = 0; i < 3; i++) {
        cat(s, 1, CatSkill.gold);
      }
      expect(svc.freeHouse(s), 1);
      final v = svc.makeVisitor(s, '2026-12-23');
      expect(v.inHouse, isTrue);
      expect(v.house, 1);
      s.cats.add(v);
      final stored = cat(s, 1, CatSkill.gold, inHouse: false);
      expect(svc.putInHouse(s, stored.id, house: 0), isFalse);
      expect(svc.putInHouse(s, stored.id, house: 1), isTrue);
      expect(s.catsIn(1).length, 2);
      final one = svc.housePerMinute(s);
      expect(one, greaterThan(0));
      expect(s.allHouseCats.length, 5);
    });

    test('furniture stands in one house only', () async {
      final game = GameController(runTimers: false, storage: StorageService.memory());
      await game.initialize();
      final s = game.save;
      s.gold = 1 << 30;
      for (var i = 0; i < 3; i++) {
        expect(game.expandHouse(), isTrue);
      }
      expect(game.houseCount, 2);
      s.counts[FurnitureKind.plant] = 4;
      s.counts[FurnitureKind.plantRare] = 1;
      expect(game.room.available(FurnitureKind.plant), 1);
      expect(game.placeAnywhere(FurnitureKind.plant), isNotNull);
      // Four monstera pots owned, still only one stands.
      expect(game.room.available(FurnitureKind.plant), 0);
      expect(game.placeAnywhere(FurnitureKind.plant), isNull);
      game.showHouse(1);
      expect(game.currentHouse, 1);
      // Not in the second house either.
      expect(game.room.available(FurnitureKind.plant), 0);
      expect(game.placeAnywhere(FurnitureKind.plant), isNull);
      expect(game.roomOf(0).placedCount(FurnitureKind.plant) +
          game.roomOf(1).placedCount(FurnitureKind.plant), 1);
      // A different rarity is a different piece.
      expect(game.placeAnywhere(FurnitureKind.plantRare), isNotNull);
      // Putting the pot away lets it stand in the other house.
      game.showHouse(0);
      final pot = game.room.placed.firstWhere((p) => p.spec.kind == FurnitureKind.plant);
      game.storeItem(pot);
      game.showHouse(1);
      expect(game.placeAnywhere(FurnitureKind.plant), isNotNull);
    });

    test('older saves with a kind standing twice keep only one', () {
      final s = SaveData.fresh('2026-12-22');
      s.counts[FurnitureKind.plant] = 3;
      s.houses.first.placed = [
        ...s.houses.first.placed,
        const PlacedRecord(FurnitureKind.plant, 0, 0),
        const PlacedRecord(FurnitureKind.plant, 2, 0),
      ];
      s.houses.add(HouseSave()..placed = [const PlacedRecord(FurnitureKind.plant, 1, 1)]);
      final back = SaveData.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>);
      final all = [for (final h in back.houses) ...h.placed];
      expect(all.where((p) => p.kind == FurnitureKind.plant).length, 1);
      expect(back.counts[FurnitureKind.plant], 3);
      for (final k in FurnitureKind.values) {
        expect(all.where((p) => p.kind == k).length, lessThanOrEqualTo(1));
      }
    });

    test('houses save and load, and old saves move into house 1', () {
      final s = SaveData.fresh('2026-12-22');
      s.houses.add(HouseSave()..level = 2);
      s.currentHouse = 1;
      s.cats.first.house = 1;
      final json = jsonEncode(s.toJson());
      final back = SaveData.fromJson(jsonDecode(json) as Map<String, Object?>);
      expect(back.houses.length, 2);
      expect(back.houses[1].level, 2);
      expect(back.currentHouse, 1);
      expect(back.cats.first.house, 1);
      expect(jsonEncode(back.toJson()), json);

      final legacy = s.toJson()
        ..remove('houses')
        ..remove('currentHouse')
        ..['houseLevel'] = 3
        ..['placed'] = [for (final p in SaveData.fresh('x').placed) p.toJson()];
      for (final c in (legacy['cats'] as List)) {
        (c as Map).remove('house');
      }
      final old = SaveData.fromJson(jsonDecode(jsonEncode(legacy)) as Map<String, Object?>);
      expect(old.houses.length, 1);
      expect(old.houseLevel, 3);
      expect(old.placed.length, SaveData.fresh('x').placed.length);
      expect(old.cats.every((c) => c.house == 0), isTrue);
    });
  });

  group('daily missions', () {
    test('three a day, new ones the next day', () {
      final svc = GameService(random: math.Random(5));
      final s = SaveData.fresh('2026-12-22');
      expect(svc.refreshMissions(s, '2026-12-22'), isTrue);
      expect(s.missions.length, Missions.perDay);
      expect(s.missions.map((m) => m.kind).toSet().length, Missions.perDay);
      expect(svc.refreshMissions(s, '2026-12-22'), isFalse);
      s.missions.first.progress = 1;
      expect(svc.refreshMissions(s, '2026-12-23'), isTrue);
      expect(s.missions.every((m) => m.progress == 0 && !m.claimed), isTrue);
    });

    test('progress stops at the goal, rewards are taken once, then the bonus', () {
      final svc = GameService(random: math.Random(5));
      final s = SaveData.fresh('2026-12-22')..gold = 0;
      s.missions = [
        Mission(MissionKind.clearStages),
        Mission(MissionKind.punch),
        Mission(MissionKind.cages),
      ];
      s.missionDay = '2026-12-22';
      expect(svc.missionClaimable(s), isFalse);
      svc.addMission(s, MissionKind.cages, 25);
      expect(s.missions[2].progress, MissionKind.cages.target);
      expect(svc.claimMission(s, 0), isNull);
      expect(svc.claimMission(s, 2), MissionKind.cages.reward);
      expect(svc.claimMission(s, 2), isNull);
      expect(s.gold, MissionKind.cages.reward);
      expect(svc.missionBonusReady(s), isFalse);
      s.punches = 1;
      expect(svc.usePunch(s), isTrue);
      for (var i = 0; i < 3; i++) {
        svc.stageCleared(s, StageDef.all[0], const [], 10);
      }
      expect(svc.claimMission(s, 0), isNotNull);
      expect(svc.claimMission(s, 1), isNotNull);
      final d = s.diamonds;
      expect(svc.missionBonusReady(s), isTrue);
      expect(svc.claimMissionBonus(s), Missions.bonusDiamonds);
      expect(s.diamonds, d + Missions.bonusDiamonds);
      expect(svc.claimMissionBonus(s), isNull);
      expect(svc.missionClaimable(s), isFalse);
    });

    test('missions save and load', () {
      final s = SaveData.fresh('2026-12-22');
      s.missionDay = '2026-12-22';
      s.missions = [Mission(MissionKind.rainbow, progress: 1, claimed: true), Mission(MissionKind.bombs, progress: 2)];
      s.missionBonusClaimed = false;
      final back = SaveData.fromJson(jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>);
      expect(back.missionDay, '2026-12-22');
      expect(back.missions.map((m) => [m.kind, m.progress, m.claimed]).toList(), [
        [MissionKind.rainbow, 1, true],
        [MissionKind.bombs, 2, false],
      ]);
    });
  });
}
