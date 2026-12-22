import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:convert';
import 'dart:math' as math;
import 'package:cat_moving_center/core/korean.dart';
import 'package:cat_moving_center/core/models/catalog.dart';
import 'package:cat_moving_center/core/models/save_data.dart';
import 'package:cat_moving_center/core/models/stage_data.dart';
import 'package:cat_moving_center/core/services/game_service.dart';

void check(bool ok, String what) => expect(ok, isTrue, reason: what);

void main() {
  test('economy and save rules', () {
  final svc = GameService(random: math.Random(3));
  final s = SaveData.fresh('2026-12-16');
  check(svc.comfort(s) == 5, 'fresh comfort 5 (${svc.comfort(s)})');
  final pm = svc.housePerMinute(s);
  check(pm > 0, 'house earns gold');
  final paid = svc.earn(s, 60);
  check(s.gold == 6, 'earn 1 min -> 6 gold (${s.gold}, $paid)');
  final v1 = svc.dailyVisit(s, DateTime(2026, 12, 16, 9));
  check(v1 != null && v1.inHouse, 'first visit moves in');
  check(svc.dailyVisit(s, DateTime(2026, 12, 16, 22)) == null, 'one per day');
  svc.dailyVisit(s, DateTime(2026, 12, 17));
  final v4 = svc.dailyVisit(s, DateTime(2026, 12, 18));
  check(!v4!.inHouse && s.houseCats.length == 3, '4th goes to storage');
  check(svc.swap(s, v4.id, s.houseCats.first.id), 'swap');
  check(svc.upgradeBlock(s, FurnitureKind.rug) == UpgradeBlock.needCopies, 'need copies');
  s.counts[FurnitureKind.rug] = 2;
  s.gold = 10000;
  check(svc.startUpgrade(s, FurnitureKind.rug, 0) && s.levels[FurnitureKind.rug] == 1, 'upgrade starts');
  check(svc.finishUpgrade(s, 60 * 1000) == null, 'not done after a minute');
  check(svc.finishUpgrade(s, 8 * 60 * 1000) == FurnitureKind.rug && s.levels[FurnitureKind.rug] == 2, 'upgrade done');
  check(svc.upgradeBlock(s, FurnitureKind.rug) == UpgradeBlock.needCopies, 'Lv3 needs 4');
  check(svc.expandHouse(s) && s.houseLevel == 2, 'expand');
  final json = jsonEncode(s.toJson());
  final back = SaveData.fromJson(jsonDecode(json) as Map<String, Object?>);
  check(jsonEncode(back.toJson()) == json, 'json round trip');
  check(StageDef.all.every((st) => st.furniture.length >= StageDef.goal), 'stages have 3+ furniture');
  final off = SaveData.fresh('x')..lastSeenMillis = 1000;
  final got = svc.earnOffline(off, 1000 + 3600 * 1000);
  check(got > 0, 'offline gold for an hour');
  });

  test('new visitors bring coats the player does not have yet', () {
    final svc = GameService(random: math.Random(7));
    final s = SaveData.fresh('2026-12-16');
    for (var i = 0; i < CatBreed.values.length - 1; i++) {
      s.cats.add(svc.makeVisitor(s, 'd$i'));
    }
    final coats = s.cats.map((c) => c.breed).toSet();
    expect(coats.length, CatBreed.values.length);
  });

  test('Korean particles follow the last syllable', () {
    expect(withParticle('소파', '을', '를'), '소파를');
    expect(withParticle('화분', '을', '를'), '화분을');
    expect(withParticle('치즈', '과', '와'), '치즈와');
    expect(withParticle('호랑', '과', '와'), '호랑과');
  });

  test('furniture lists change once a day and can be bought new', () {
    final svc = GameService(random: math.Random(11));
    final s = SaveData.fresh('2026-12-17');
    expect(svc.refreshOffers(s, '2026-12-17'), isTrue);
    expect(svc.refreshOffers(s, '2026-12-17'), isFalse, reason: 'once a day');
    for (final st in StageDef.all) {
      final list = s.offers[st.number]!;
      expect(list.length, StageDef.goal);
      expect(list.every((k) => st.pool.contains(k.base)), isTrue, reason: 'stage ${st.number} uses its pool');
      if (st.number < 11) {
        expect(list.where((k) => k.base == FurnitureKind.catHouse).length, lessThanOrEqualTo(1));
      }
      expect(svc.offerFor(s, st).furniture, list);
    }
    final first = {for (final e in s.offers.entries) e.key: List.of(e.value)};
    expect(svc.refreshOffers(s, '2026-12-18'), isTrue);
    expect(s.offersDay, '2026-12-18');
    final changed = StageDef.all.where((st) => !listEquals(first[st.number], s.offers[st.number]));
    expect(changed, isNotEmpty, reason: 'a new day brings new lists');

    final stage = StageDef.all[4];
    expect(stage.refreshCost, 100);
    s.gold = 99;
    expect(svc.buyRefresh(s, stage), isFalse);
    expect(s.gold, 99);
    s.gold = 250;
    final before = List.of(s.offers[stage.number]!);
    expect(svc.buyRefresh(s, stage), isTrue);
    expect(s.gold, 150);
    expect(listEquals(before, s.offers[stage.number]), isFalse);

    final back = SaveData.fromJson(
        jsonDecode(jsonEncode(s.toJson())) as Map<String, Object?>);
    expect(back.offersDay, '2026-12-18');
    for (final st in StageDef.all) {
      expect(back.offers[st.number], s.offers[st.number]);
    }
  });

  test('boxes start at stage 7 or where the top has holes; 2-hit boxes only in stages 16-24', () {
    for (final st in StageDef.all) {
      final holes = st.layout.cut.any((c) => c > 0);
      expect(st.boxes > 0, st.number >= 7 || holes, reason: 'stage ${st.number}');
      expect(st.toughBoxes > 0, st.number >= 16, reason: 'stage ${st.number}');
    }
  });
}
