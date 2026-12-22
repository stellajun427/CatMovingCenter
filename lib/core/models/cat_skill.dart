import 'dart:math' as math;

/// The one skill each cat brings, rolled at random when it arrives.
/// Only cats living in a house (any house) use their skill.
enum CatSkill {
  /// More seconds on every stage.
  time,

  /// More gold for clearing a stage.
  gold,

  /// Better furniture grades more often (3★ and up).
  goodFurniture,

  /// Higher-star cats visit more often (4★ and up).
  highCat,

  /// A line bomb on the board when a stage starts (5★ only).
  startLine,

  /// A 3×3 bomb on the board when a stage starts (5★ only).
  startBomb,

  /// A rainbow bomb on the board when a stage starts (5★ only).
  startRainbow,
}

extension CatSkillInfo on CatSkill {
  /// Lowest cat star that can get this skill.
  int get minStars => switch (this) {
        CatSkill.time || CatSkill.gold => 1,
        CatSkill.goodFurniture => 3,
        CatSkill.highCat => 4,
        CatSkill.startLine || CatSkill.startBomb || CatSkill.startRainbow => 5,
      };

  String get label => switch (this) {
        CatSkill.time => '시간 추가',
        CatSkill.gold => '클리어 골드 보너스',
        CatSkill.goodFurniture => '좋은 가구 확률',
        CatSkill.highCat => '고등급 고양이 확률',
        CatSkill.startLine => '시작 줄 폭탄',
        CatSkill.startBomb => '시작 3×3 폭탄',
        CatSkill.startRainbow => '시작 무지개 폭탄',
      };

  /// The skill's number for a cat with [stars] (seconds, %, %p or bombs).
  int value(int stars) {
    final s = stars.clamp(1, 5);
    return switch (this) {
      CatSkill.time => const [0, 2, 3, 5, 7, 10][s],
      CatSkill.gold => const [0, 5, 10, 15, 20, 30][s],
      CatSkill.goodFurniture => const [0, 0, 0, 2, 4, 7][s],
      CatSkill.highCat => const [0, 0, 0, 0, 3, 5][s],
      CatSkill.startLine || CatSkill.startBomb || CatSkill.startRainbow =>
        s >= 5 ? 1 : 0,
    };
  }

  /// One short line, e.g. "스테이지 시간 +5초".
  String describe(int stars) {
    final v = value(stars);
    return switch (this) {
      CatSkill.time => '스테이지 시간 +$v초',
      CatSkill.gold => '클리어 골드 +$v%',
      CatSkill.goodFurniture => '좋은 등급 가구 +$v%p',
      CatSkill.highCat => '높은 등급 고양이 +$v%p',
      CatSkill.startLine => '시작할 때 줄 폭탄 $v개',
      CatSkill.startBomb => '시작할 때 3×3 폭탄 $v개',
      CatSkill.startRainbow => '시작할 때 무지개 폭탄 $v개',
    };
  }

  /// Skills a cat with [stars] can get.
  static List<CatSkill> poolFor(int stars) =>
      [for (final k in CatSkill.values) if (k.minStars <= stars) k];

  static CatSkill roll(math.Random rng, int stars) {
    final pool = poolFor(stars);
    return pool[rng.nextInt(pool.length)];
  }
}

/// What all the cats living in houses add up to.
class SkillBonus {
  int seconds = 0;
  int goldPercent = 0;
  int furniturePoints = 0;
  int catPoints = 0;
  int startLine = 0;
  int startBomb = 0;
  int startRainbow = 0;

  bool get isEmpty =>
      seconds == 0 &&
      goldPercent == 0 &&
      furniturePoints == 0 &&
      catPoints == 0 &&
      startLine == 0 &&
      startBomb == 0 &&
      startRainbow == 0;

  void add(CatSkill skill, int stars) {
    final v = skill.value(stars);
    switch (skill) {
      case CatSkill.time:
        seconds += v;
      case CatSkill.gold:
        goldPercent += v;
      case CatSkill.goodFurniture:
        furniturePoints += v;
      case CatSkill.highCat:
        catPoints += v;
      case CatSkill.startLine:
        startLine += v;
      case CatSkill.startBomb:
        startBomb += v;
      case CatSkill.startRainbow:
        startRainbow += v;
    }
  }

  /// Lines for the stage ready card, e.g. "시간 +5초".
  List<String> get lines => [
        if (seconds > 0) '시간 +$seconds초',
        if (goldPercent > 0) '클리어 골드 +$goldPercent%',
        if (furniturePoints > 0) '좋은 가구 +$furniturePoints%p',
        if (catPoints > 0) '고등급 고양이 +$catPoints%p',
        if (startLine > 0) '줄 폭탄 $startLine개',
        if (startBomb > 0) '3×3 폭탄 $startBomb개',
        if (startRainbow > 0) '무지개 폭탄 $startRainbow개',
      ];
}
