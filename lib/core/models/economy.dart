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
    return 60 * FurnitureInfo.of(kind).area * step[level];
  }

  static const _levelMult = [0.0, 1.0, 1.6, 2.4, 3.5, 5.0];

  /// Comfort one placed piece of furniture adds to the house. Each comfort
  /// point makes every cat earn 5% more gold.
  static double comfort(FurnitureKind kind, int level) =>
      FurnitureInfo.of(kind).area * _levelMult[level];

  /// Luck one placed piece adds. Luck makes higher-star cats visit more often.
  static int luck(FurnitureKind kind, int level) =>
      FurnitureInfo.of(kind).area * level;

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
  static List<double> starOdds(int luck) {
    final w = [
      for (var s = 0; s <= maxStars; s++)
        s == 0 ? 0.0 : _baseStarWeights[s] * (1 + luck * 0.02 * (s - 1)),
    ];
    final total = w.fold<double>(0, (a, b) => a + b);
    return [for (final x in w) x / total];
  }

  static int rollStars(math.Random rng, int luck) {
    final odds = starOdds(luck);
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

  /// Gold to expand the house to [level] (1-based; level 1 is the start).
  static const houseCosts = <int>[0, 0, 800, 3000, 9000];

  static int get maxHouseLevel => houseSizes.length;

  // ------------------------------------------------------------- stages

  /// Gold reward for clearing a stage with [secondsLeft] on the clock.
  static int clearReward(int stageNumber, int secondsLeft) =>
      30 + stageNumber * 10 + secondsLeft;
}
