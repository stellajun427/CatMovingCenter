import 'dart:math' as math;

import '../models/catalog.dart';
import '../models/economy.dart';
import '../models/save_data.dart';
import '../models/stage_data.dart';

/// Why a furniture upgrade is or isn't possible right now.
enum UpgradeBlock { none, maxLevel, busy, needCopies, needGold }

/// What clearing a stage paid.
class ClearReward {
  const ClearReward(this.gold, this.diamonds);
  final int gold;

  /// Diamonds for a first clear, or 0.
  final int diamonds;
}

/// An attendance reward that was just given.
class Attendance {
  const Attendance(this.day, this.diamonds);

  /// Day of the 7-day cycle, 1..7.
  final int day;
  final int diamonds;
}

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

  /// Furniture stars: the star level of every kind you own, each kind
  /// counted once.
  int starSum(SaveData s) => FurnitureKind.values
      .where((k) => s.counts[k]! > 0)
      .fold(0, (sum, k) => sum + s.levels[k]!);

  UpgradeBlock upgradeBlock(SaveData s, FurnitureKind kind) {
    final level = s.levels[kind]!;
    if (level >= Economy.maxFurnitureLevel) return UpgradeBlock.maxLevel;
    if (s.upgradeKind != null) return UpgradeBlock.busy;
    if (s.counts[kind]! < Economy.copiesForLevel(level + 1)) {
      return UpgradeBlock.needCopies;
    }
    if (s.gold < Economy.upgradeCost(kind, level + 1)) {
      return UpgradeBlock.needGold;
    }
    return UpgradeBlock.none;
  }

  /// Pays the gold and starts the timed upgrade. The new star comes when
  /// the time is up ([finishUpgrade]).
  bool startUpgrade(SaveData s, FurnitureKind kind, int nowMillis) {
    if (upgradeBlock(s, kind) != UpgradeBlock.none) return false;
    final next = s.levels[kind]! + 1;
    s.gold -= Economy.upgradeCost(kind, next);
    s.upgradeKind = kind;
    s.upgradeDoneMillis =
        nowMillis + Economy.upgradeTime(kind, next).inMilliseconds;
    return true;
  }

  /// Time left on the running upgrade, or null when none is running.
  Duration? upgradeLeft(SaveData s, int nowMillis) {
    if (s.upgradeKind == null) return null;
    final ms = s.upgradeDoneMillis - nowMillis;
    return Duration(milliseconds: ms < 0 ? 0 : ms);
  }

  /// Finishes the running upgrade if its time is up. Returns the kind that
  /// got a new star.
  FurnitureKind? finishUpgrade(SaveData s, int nowMillis) {
    final kind = s.upgradeKind;
    if (kind == null || nowMillis < s.upgradeDoneMillis) return null;
    s.levels[kind] =
        (s.levels[kind]! + 1).clamp(1, Economy.maxFurnitureLevel);
    s.upgradeKind = null;
    s.upgradeDoneMillis = 0;
    return kind;
  }

  int? speedUpCost(SaveData s, int nowMillis) {
    final left = upgradeLeft(s, nowMillis);
    return left == null ? null : Economy.speedUpCost(left);
  }

  /// Finishes the running upgrade now, paying diamonds when 10 minutes or
  /// more are left. Returns the kind, or null if it couldn't.
  FurnitureKind? speedUp(SaveData s, int nowMillis) {
    final cost = speedUpCost(s, nowMillis);
    if (cost == null || s.diamonds < cost) return null;
    s.diamonds -= cost;
    s.upgradeDoneMillis = nowMillis;
    return finishUpgrade(s, nowMillis);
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

  /// Calls the next cat right now, for diamonds. Doesn't change the daily
  /// visit, so the midnight cat still comes.
  int? callCost(SaveData s, String today) {
    final used = s.callDay == today ? s.callsToday : 0;
    return used >= Economy.callCosts.length ? null : Economy.callCosts[used];
  }

  int callsLeft(SaveData s, String today) =>
      Economy.callCosts.length - (s.callDay == today ? s.callsToday : 0);

  OwnedCat? callNow(SaveData s, DateTime now) {
    final today = dayKey(now);
    final cost = callCost(s, today);
    if (cost == null || s.diamonds < cost) return null;
    s.diamonds -= cost;
    if (s.callDay != today) {
      s.callDay = today;
      s.callsToday = 0;
    }
    s.callsToday++;
    final cat = makeVisitor(s, today);
    s.cats.add(cat);
    return cat;
  }

  /// Sends a cat to a new family for gold. The last cat can't go.
  /// Returns the gold, or null.
  int? adopt(SaveData s, int catId) {
    if (s.cats.length <= 1) return null;
    final cat = s.cats.where((c) => c.id == catId).firstOrNull;
    if (cat == null) return null;
    s.cats.remove(cat);
    final gold = Economy.adoptGold(cat.stars);
    s.gold += gold;
    return gold;
  }

  // ------------------------------------------------------------ diamonds

  /// Gives today's attendance diamonds, once a day.
  Attendance? attend(SaveData s, String today) {
    if (s.lastAttendanceDay == today) return null;
    s.lastAttendanceDay = today;
    final i = s.attendanceDays % Economy.attendanceRewards.length;
    s.attendanceDays++;
    final d = Economy.attendanceRewards[i];
    s.diamonds += d;
    return Attendance(i + 1, d);
  }

  bool buyGold(SaveData s, int pack) {
    final (cost, gold) = Economy.goldPacks[pack];
    if (s.diamonds < cost) return false;
    s.diamonds -= cost;
    s.gold += gold;
    return true;
  }

  /// For now a diamond pack is given with no payment.
  void buyDiamonds(SaveData s, int pack) {
    s.diamonds += Economy.diamondPacks[pack].$1;
  }

  bool buyPunches(SaveData s, {bool bundle = false}) {
    final (n, cost) =
        bundle ? Economy.punchBundle : (1, Economy.punchPrice);
    if (s.diamonds < cost) return false;
    s.diamonds -= cost;
    s.punches += n;
    return true;
  }

  /// 냥냥펀치 bought for gold today.
  int punchGoldBought(SaveData s, String today) =>
      s.punchGoldDay == today ? s.punchGoldToday : 0;

  /// Buys one 냥냥펀치 for gold, up to [Economy.punchGoldPerDay] a day.
  bool buyPunchWithGold(SaveData s, String today) {
    if (punchGoldBought(s, today) >= Economy.punchGoldPerDay) return false;
    if (s.gold < Economy.punchGoldPrice) return false;
    if (s.punchGoldDay != today) {
      s.punchGoldDay = today;
      s.punchGoldToday = 0;
    }
    s.gold -= Economy.punchGoldPrice;
    s.punchGoldToday++;
    s.punches++;
    return true;
  }

  bool usePunch(SaveData s) {
    if (s.punches <= 0) return false;
    s.punches--;
    return true;
  }

  // ------------------------------------------------------------ stages

  /// Stars still missing before [stage] opens (0 when enough).
  int missingStars(SaveData s, StageDef stage) {
    final need = Economy.starsToUnlock(stage.number) - starSum(s);
    return need > 0 ? need : 0;
  }

  /// A stage opens once the one before it is cleared and you have enough
  /// furniture stars. A stage you've cleared stays open.
  bool isUnlocked(SaveData s, StageDef stage) =>
      stage.number <= s.clearedStage ||
      (stage.number == s.clearedStage + 1 && missingStars(s, stage) == 0);

  // ------------------------------------------------------- stage offers

  /// Draws a furniture list for [stage] from its pool. Each piece's
  /// rarity is rolled on its own; later stages give rarer pieces more often.
  List<FurnitureKind> rollOffer(StageDef stage) {
    final pool = stage.pool;
    final out = <FurnitureKind>[];
    while (out.length < StageDef.goal) {
      final k = pool[_rng.nextInt(pool.length)];
      // At most one cat house, except on the last stages.
      if (k == FurnitureKind.catHouse &&
          stage.number < 11 &&
          out.any((x) => x.base == FurnitureKind.catHouse)) {
        continue;
      }
      out.add(k.withRarity(Economy.rollRarity(_rng, stage.number)));
    }
    return out;
  }

  /// Draws new lists for every stage once a day. Returns true if it did.
  bool refreshOffers(SaveData s, String today) {
    if (s.offersDay == today) {
      // Stages added since today's lists were drawn get one now.
      var added = false;
      for (final st in StageDef.all) {
        if (s.offers[st.number] == null) {
          s.offers[st.number] = rollOffer(st);
          added = true;
        }
      }
      return added;
    }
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
  /// gold is paid, plus diamonds the first time.
  ClearReward stageCleared(SaveData s, StageDef stage,
      List<FurnitureKind> collected, int secondsLeft) {
    addFurniture(s, collected);
    var diamonds = 0;
    if (stage.number > s.clearedStage) {
      s.clearedStage = stage.number;
      diamonds = Economy.firstClearDiamonds(stage.number);
      s.diamonds += diamonds;
    }
    final gold = Economy.clearReward(stage.number, secondsLeft);
    s.gold += gold;
    return ClearReward(gold, diamonds);
  }

  /// Extra furniture moved after the stage was already cleared.
  void addFurniture(SaveData s, Iterable<FurnitureKind> kinds) {
    for (final k in kinds) {
      s.counts[k] = s.counts[k]! + 1;
    }
  }
}
