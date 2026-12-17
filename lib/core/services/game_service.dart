import 'dart:math' as math;

import '../models/catalog.dart';
import '../models/economy.dart';
import '../models/save_data.dart';
import '../models/stage_data.dart';

/// Why a furniture upgrade is or isn't possible right now.
enum UpgradeBlock { none, maxLevel, needCopies, needGold }

/// Game rules that change [SaveData]. Pure Dart: no Flutter here.
class GameService {
  GameService({math.Random? random}) : _rng = random ?? math.Random();

  final math.Random _rng;

  // ------------------------------------------------------------ house stats

  double comfort(SaveData s) => s.placed.fold(
      0.0, (sum, p) => sum + Economy.comfort(p.kind, s.levels[p.kind]!));

  int luck(SaveData s) =>
      s.placed.fold(0, (sum, p) => sum + Economy.luck(p.kind, s.levels[p.kind]!));

  double catPerMinute(SaveData s, OwnedCat cat) =>
      Economy.catGoldPerMinute(cat.goldGain, comfort(s));

  double housePerMinute(SaveData s) => s.houseCats
      .fold(0.0, (sum, c) => sum + catPerMinute(s, c));

  /// Cats in the house earn gold for [seconds]. Returns how many whole coins
  /// each cat brought in (for the "+N" bubbles); the total is added to gold.
  Map<int, int> earn(SaveData s, double seconds) {
    final cats = s.houseCats;
    if (cats.isEmpty || seconds <= 0) return const {};
    final c = comfort(s);
    final shares = <int, double>{
      for (final cat in cats)
        cat.id: Economy.catGoldPerMinute(cat.goldGain, c) * seconds / 60,
    };
    final total = shares.values.fold(0.0, (a, b) => a + b) + s.goldFraction;
    final paid = total.floor();
    s.goldFraction = total - paid;
    s.gold += paid;
    if (paid == 0) return const {};
    // Split the coins between the cats for display.
    final sum = shares.values.fold(0.0, (a, b) => a + b);
    final out = <int, int>{};
    var given = 0;
    final ids = shares.keys.toList();
    for (var i = 0; i < ids.length; i++) {
      final n = i == ids.length - 1
          ? paid - given
          : (paid * shares[ids[i]]! / sum).round();
      out[ids[i]] = n;
      given += n;
    }
    return out;
  }

  /// Gold earned while the game was closed (capped). Returns coins added.
  int earnOffline(SaveData s, int nowMillis) {
    final last = s.lastSeenMillis;
    s.lastSeenMillis = nowMillis;
    if (last <= 0 || nowMillis <= last) return 0;
    final cap = Economy.offlineCapHours * 3600.0;
    final seconds = math.min((nowMillis - last) / 1000.0, cap);
    if (seconds < 30) return 0;
    final before = s.gold;
    earn(s, seconds);
    return s.gold - before;
  }

  // ------------------------------------------------------------ furniture

  UpgradeBlock upgradeBlock(SaveData s, FurnitureKind kind) {
    final level = s.levels[kind]!;
    if (level >= Economy.maxFurnitureLevel) return UpgradeBlock.maxLevel;
    if (s.counts[kind]! < Economy.copiesForLevel(level + 1)) {
      return UpgradeBlock.needCopies;
    }
    if (s.gold < Economy.upgradeCost(kind, level + 1)) {
      return UpgradeBlock.needGold;
    }
    return UpgradeBlock.none;
  }

  bool upgrade(SaveData s, FurnitureKind kind) {
    if (upgradeBlock(s, kind) != UpgradeBlock.none) return false;
    final next = s.levels[kind]! + 1;
    s.gold -= Economy.upgradeCost(kind, next);
    s.levels[kind] = next;
    return true;
  }

  int? nextHouseCost(SaveData s) => s.houseLevel >= Economy.maxHouseLevel
      ? null
      : Economy.houseCosts[s.houseLevel + 1];

  bool expandHouse(SaveData s) {
    final cost = nextHouseCost(s);
    if (cost == null || s.gold < cost) return false;
    s.gold -= cost;
    s.houseLevel++;
    return true;
  }

  // ------------------------------------------------------------ cats

  /// One cat visits per calendar day. Returns the new cat, or null if a cat
  /// already came today. A new cat moves in if there is room, otherwise it
  /// waits in storage.
  OwnedCat? dailyVisit(SaveData s, DateTime now) {
    final today = dayKey(now);
    if (s.lastVisitDay == today) return null;
    s.lastVisitDay = today;
    final cat = makeVisitor(s, today);
    s.cats.add(cat);
    return cat;
  }

  OwnedCat makeVisitor(SaveData s, String today) {
    final stars = Economy.rollStars(_rng, luck(s));
    final used = s.cats.map((c) => c.name).toSet();
    final free = catNames.where((n) => !used.contains(n)).toList();
    final name = free.isEmpty
        ? catNames[_rng.nextInt(catNames.length)]
        : free[_rng.nextInt(free.length)];
    // Prefer a coat the player doesn't have yet, so new visitors look new.
    final owned = s.cats.map((c) => c.breed).toSet();
    final fresh = CatBreed.values.where((b) => !owned.contains(b)).toList();
    final breeds = fresh.isEmpty ? CatBreed.values : fresh;
    return OwnedCat(
      id: s.nextCatId++,
      name: name,
      breed: breeds[_rng.nextInt(breeds.length)],
      stars: stars,
      goldGain: Economy.rollGoldGain(_rng, stars),
      inHouse: s.houseCats.length < Economy.maxCatsInHouse,
      arrivedOn: today,
    );
  }

  bool putInHouse(SaveData s, int catId) {
    final cat = s.cats.where((c) => c.id == catId).firstOrNull;
    if (cat == null || cat.inHouse) return false;
    if (s.houseCats.length >= Economy.maxCatsInHouse) return false;
    cat.inHouse = true;
    return true;
  }

  bool putInStorage(SaveData s, int catId) {
    final cat = s.cats.where((c) => c.id == catId).firstOrNull;
    if (cat == null || !cat.inHouse) return false;
    cat.inHouse = false;
    return true;
  }

  /// Swap a stored cat with one in the house.
  bool swap(SaveData s, int storedId, int houseId) {
    final a = s.cats.where((c) => c.id == storedId).firstOrNull;
    final b = s.cats.where((c) => c.id == houseId).firstOrNull;
    if (a == null || b == null || a.inHouse || !b.inHouse) return false;
    a.inHouse = true;
    b.inHouse = false;
    return true;
  }

  // ------------------------------------------------------------ stages

  bool isUnlocked(SaveData s, StageDef stage) =>
      stage.number <= s.clearedStage + 1;

  // ------------------------------------------------------- stage offers

  /// Draws a furniture list for [stage] from its pool.
  List<FurnitureKind> rollOffer(StageDef stage) {
    final pool = stage.pool;
    final out = <FurnitureKind>[];
    while (out.length < StageDef.goal) {
      final k = pool[_rng.nextInt(pool.length)];
      // At most one cat house, except on the last stages.
      if (k == FurnitureKind.catHouse &&
          stage.number < 11 &&
          out.contains(FurnitureKind.catHouse)) {
        continue;
      }
      out.add(k);
    }
    return out;
  }

  /// Draws new lists for every stage once a day. Returns true if it did.
  bool refreshOffers(SaveData s, String today) {
    if (s.offersDay == today) return false;
    s.offersDay = today;
    for (final st in StageDef.all) {
      s.offers[st.number] = rollOffer(st);
    }
    return true;
  }

  /// The stage with today's furniture list.
  StageDef offerFor(SaveData s, StageDef stage) {
    final list = s.offers[stage.number];
    return list == null || list.length < StageDef.goal
        ? stage
        : stage.withFurniture(list);
  }

  /// Pays [StageDef.refreshCost] gold for a new list right away.
  bool buyRefresh(SaveData s, StageDef stage) {
    if (s.gold < stage.refreshCost) return false;
    s.gold -= stage.refreshCost;
    final old = s.offers[stage.number];
    var next = rollOffer(stage);
    for (var i = 0; i < 8 && old != null && _same(next, old); i++) {
      next = rollOffer(stage);
    }
    s.offers[stage.number] = next;
    return true;
  }

  static bool _same(List<FurnitureKind> a, List<FurnitureKind> b) =>
      a.length == b.length &&
      [for (var i = 0; i < a.length; i++) a[i] == b[i]].every((x) => x);

  /// A cleared stage: the collected furniture goes into the inventory and
  /// some gold is paid. Returns the gold reward.
  int stageCleared(SaveData s, StageDef stage, List<FurnitureKind> collected,
      int secondsLeft) {
    for (final k in collected) {
      s.counts[k] = s.counts[k]! + 1;
    }
    if (stage.number > s.clearedStage) s.clearedStage = stage.number;
    final reward = Economy.clearReward(stage.number, secondsLeft);
    s.gold += reward;
    return reward;
  }
}
