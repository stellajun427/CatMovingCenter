import 'dart:math' as math;

import 'catalog.dart';

/// All balance numbers in one place, so they are easy to tune.
class Economy {
  Economy._();

  static const maxFurnitureLevel = 5;
  static const maxCatsInHouse = 3;
  static const maxStars = 5;

  /// Copies of the same furniture you must own to reach [level]
  /// (Lv2: 2, Lv3: 4, Lv4: 8, Lv5: 16). Copies are not used up.
  static int copiesForLevel(int level) => 1 << (level - 1);

  /// Gold to upgrade [kind] to [level]. Bigger furniture costs more.
  static int upgradeCost(FurnitureKind kind, int level) {
    const step = [0, 0, 1, 3, 8, 20];
    return (60 * FurnitureInfo.of(kind).area * step[level] * rarityPower(kind.rarity))
        .round();
  }

  // ------------------------------------------------------------- rarity

  /// Last stage that never gives a 전설 piece.
  static const noLegendUpTo = 6;

  /// Chance of each rarity (일반, 고급, 희귀, 전설) on [stageNumber].
  /// Stage 1 is 85/13/2/0 and stage 24 is 55/28/13/4, rising evenly in
  /// between. 전설 stays at 0 up to stage 6, then rises evenly to 4%.
  ///
  /// [bonus] (좋은 가구 확률 skills) moves that many points off 일반.
  static List<double> rarityOdds(int stageNumber, {int bonus = 0}) =>
      shiftOdds(_baseRarityOdds(stageNumber), bonus);

  static List<double> _baseRarityOdds(int stageNumber) {
    final n = stageNumber.clamp(1, 24);
    final t = (n - 1) / 23;
    final fine = 0.13 + 0.15 * t;
    final rare = 0.02 + 0.11 * t;
    final legend =
        n <= noLegendUpTo ? 0.0 : 0.04 * (n - noLegendUpTo) / (24 - noLegendUpTo);
    return [1 - fine - rare - legend, fine, rare, legend];
  }

  static Rarity rollRarity(math.Random rng, int stageNumber, {int bonus = 0}) {
    final odds = rarityOdds(stageNumber, bonus: bonus);
    var r = rng.nextDouble();
    for (final rarity in Rarity.values) {
      r -= odds[rarity.index];
      if (r < 0) return rarity;
    }
    return Rarity.common;
  }

  static const _rarityPower = <double>[1.0, 1.5, 2.0, 3.0];

  /// How much more a rarer piece gives per star (comfort and luck), and
  /// how much more its upgrades cost in gold.
  static double rarityPower(Rarity r) => _rarityPower[r.index];

  static const _levelMult = [0.0, 1.0, 1.6, 2.4, 3.5, 5.0];

  /// Comfort one placed piece of furniture adds to the house. Each comfort
  /// point makes every cat earn 5% more gold.
  static double comfort(FurnitureKind kind, int level) =>
      FurnitureInfo.of(kind).area * _levelMult[level] * rarityPower(kind.rarity);

  /// Luck one placed piece adds. Luck makes higher-star cats visit more often.
  static int luck(FurnitureKind kind, int level) =>
      (FurnitureInfo.of(kind).area * level * rarityPower(kind.rarity)).round();

  /// Gold per minute for a cat with [goldGain], given the house [comfort].
  static double catGoldPerMinute(int goldGain, double comfort) =>
      goldGain * (1 + comfort * 0.05);

  /// Seconds between idle gold payouts.
  static const payoutSeconds = 5;

  /// Longest time away that still earns gold (hours).
  static const offlineCapHours = 8;

  // ------------------------------------------------------------- cats

  static const _baseStarWeights = [0.0, 50, 28, 15, 5.5, 1.5];

  /// Chance of each star rating (index 1..5) for a visiting cat.
  ///
  /// [bonus] (고등급 고양이 확률 skills) moves that many points off 1★.
  static List<double> starOdds(int luck, {int bonus = 0}) =>
      shiftOdds(_baseStarOdds(luck), bonus, first: 1);

  static List<double> _baseStarOdds(int luck) {
    final w = [
      for (var s = 0; s <= maxStars; s++)
        s == 0 ? 0.0 : _baseStarWeights[s] * (1 + luck * 0.02 * (s - 1)),
    ];
    final total = w.fold<double>(0, (a, b) => a + b);
    return [for (final x in w) x / total];
  }

  static int rollStars(math.Random rng, int luck, {int bonus = 0}) {
    final odds = starOdds(luck, bonus: bonus);
    var r = rng.nextDouble();
    for (var s = 1; s <= maxStars; s++) {
      r -= odds[s];
      if (r <= 0) return s;
    }
    return maxStars;
  }

  static const _goldBase = [0, 4, 6, 9, 13, 19];

  /// Gold gain stat (gold per minute before furniture bonus) for a new cat.
  static int rollGoldGain(math.Random rng, int stars) =>
      _goldBase[stars] + rng.nextInt(stars + 1);

  // ------------------------------------------------------------- house

  /// Floor grid size for each house level.
  static const houseSizes = <(int, int)>[(8, 5), (9, 6), (10, 6), (10, 7)];

  /// Gold for each house's three upgrades (to level 2, 3 and 4). After a
  /// house's third upgrade the next house opens. Each house costs much
  /// more than the one before.
  static const houseCosts = <List<int>>[
    [1000, 4000, 16000],
    [30000, 90000, 270000],
    [500000, 1500000, 4500000],
  ];

  /// Gold to upgrade house [house] (0-based) to [level] (2..4).
  static int houseCost(int house, int level) =>
      houseCosts[house.clamp(0, houseCosts.length - 1)][level - 2];

  static int get maxHouseLevel => houseSizes.length;

  /// Houses that can be opened.
  static const maxHouses = 3;

  /// Lowest share 일반 furniture and 1★ cats can be pushed down to by skills.
  static const skillFloor = 0.2;

  /// Moves [points] percentage points off the first entry of [odds] onto
  /// the others, in proportion to their share, keeping the first entry at
  /// [skillFloor] or more. Entries that are 0 stay 0.
  static List<double> shiftOdds(List<double> odds, int points, {int first = 0}) {
    if (points <= 0) return odds;
    final out = [...odds];
    final take = math.min(points / 100, math.max(0.0, out[first] - skillFloor));
    if (take <= 0) return out;
    final rest = [for (var i = first + 1; i < out.length; i++) out[i]]
        .fold<double>(0, (a, b) => a + b);
    if (rest <= 0) return out;
    out[first] -= take;
    for (var i = first + 1; i < out.length; i++) {
      out[i] += take * odds[i] / rest;
    }
    return out;
  }

  // ------------------------------------------------------------- stages

  /// Gold reward for clearing a stage with [secondsLeft] on the clock.
  static int clearReward(int stageNumber, int secondsLeft) =>
      30 + stageNumber * 10 + secondsLeft;

  /// Furniture stars needed to open each stage (index = stage number).
  /// A stage also needs the one before it cleared.
  static const unlockStars = <int>[
    0, 0, 3, 4, 5, 7, 8, 10, 12, 14, 16, 19, 22, // stages 1-12
    25, 28, 31, 35, 39, 43, 47, 52, 57, 62, 68, 74, // stages 13-24
  ];

  static int starsToUnlock(int stageNumber) =>
      stageNumber < unlockStars.length ? unlockStars[stageNumber] : unlockStars.last;

  // ------------------------------------------------------------- diamonds

  /// Diamonds for each day of the 7-day attendance cycle.
  static const attendanceRewards = <int>[10, 10, 15, 15, 20, 20, 50];

  /// Diamonds for clearing a stage for the first time.
  static int firstClearDiamonds(int stageNumber) => stageNumber * 10;

  /// Gold you can buy with diamonds: (diamonds, gold).
  static const goldPacks = <(int, int)>[(10, 500), (50, 3000), (100, 7000)];

  /// Diamond packs in the shop: (diamonds, price label). For now buying a
  /// pack simply adds the diamonds; there is no real payment yet.
  static const diamondPacks = <(int, String)>[
    (60, '₩1,200'),
    (330, '₩5,900'),
    (700, '₩12,000'),
    (1800, '₩29,000'),
  ];

  /// Diamond cost of calling the next cat now, for the 1st, 2nd and 3rd
  /// call of the day.
  static const callCosts = <int>[30, 60, 100];

  // ------------------------------------------------------------- items

  static const punchPrice = 10;
  static const punchBundle = (5, 45);

  /// 냥냥펀치 can also be bought one at a time for gold, up to
  /// [punchGoldPerDay] a day (the count starts over at local midnight);
  /// after that only diamonds.
  static const punchGoldPrice = 300;
  static const punchGoldPerDay = 5;
  static const punchesPerStage = 3;
  static const startPunches = 3;

  // ------------------------------------------------------------- upgrade time

  static const _upgradeMinutes = [0, 0, 5, 30, 120, 360];

  /// How long an upgrade of [kind] to [level] takes. Bigger furniture
  /// takes longer.
  static Duration upgradeTime(FurnitureKind kind, int level) {
    final area = FurnitureInfo.of(kind).area;
    final mult = area <= 2 ? 1.0 : (area <= 4 ? 1.5 : 2.0);
    return Duration(minutes: (_upgradeMinutes[level] * mult).round());
  }

  /// Under this much time left, speeding up is free.
  static const freeSpeedUp = Duration(minutes: 10);

  /// Diamonds to finish an upgrade now: free under 10 minutes, then
  /// 1 diamond per 10 minutes left, rounded up.
  static int speedUpCost(Duration left) {
    if (left < freeSpeedUp) return 0;
    return (left.inSeconds / 600).ceil();
  }

  // ------------------------------------------------------------- adoption

  static const _adoptGold = [0, 50, 150, 400, 1000, 2500];

  /// Gold for sending a cat with [stars] to a new family.
  static int adoptGold(int stars) => _adoptGold[stars.clamp(1, maxStars)];
}
