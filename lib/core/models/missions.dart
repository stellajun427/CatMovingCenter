import 'dart:math' as math;

/// Kinds of daily missions.
enum MissionKind {
  clearStages,
  moveFurniture,
  bombs,
  rainbow,
  cages,
  punch,
  upgrade,
  catGold,
}

extension MissionKindInfo on MissionKind {
  /// How many it takes.
  int get target => switch (this) {
        MissionKind.clearStages => 3,
        MissionKind.moveFurniture => 5,
        MissionKind.bombs => 3,
        MissionKind.rainbow => 1,
        MissionKind.cages => 10,
        MissionKind.punch => 1,
        MissionKind.upgrade => 1,
        MissionKind.catGold => 500,
      };

  /// Gold for finishing it.
  int get reward => switch (this) {
        MissionKind.clearStages => 400,
        MissionKind.moveFurniture => 300,
        MissionKind.bombs => 300,
        MissionKind.rainbow => 400,
        MissionKind.cages => 400,
        MissionKind.punch => 200,
        MissionKind.upgrade => 500,
        MissionKind.catGold => 300,
      };

  String get title => switch (this) {
        MissionKind.clearStages => '스테이지 $target번 클리어',
        MissionKind.moveFurniture => '가구 $target개 옮기기',
        MissionKind.bombs => '폭탄 $target번 터뜨리기',
        MissionKind.rainbow => '무지개 폭탄 $target번 터뜨리기',
        MissionKind.cages => '우리 $target개 부수기',
        MissionKind.punch => '냥냥펀치 $target번 쓰기',
        MissionKind.upgrade => '가구 $target번 강화하기',
        MissionKind.catGold => '고양이 골드 $target 모으기',
      };
}

/// One of today's missions.
class Mission {
  Mission(this.kind, {this.progress = 0, this.claimed = false});
  final MissionKind kind;
  int progress;
  bool claimed;

  bool get done => progress >= kind.target;
  bool get claimable => done && !claimed;

  Map<String, Object?> toJson() =>
      {'kind': kind.name, 'progress': progress, 'claimed': claimed};

  static Mission? fromJson(Map<String, Object?> j) {
    final kind =
        MissionKind.values.where((k) => k.name == j['kind']).firstOrNull;
    if (kind == null) return null;
    return Mission(kind,
        progress: (j['progress'] as num?)?.toInt() ?? 0,
        claimed: j['claimed'] as bool? ?? false);
  }
}

class Missions {
  Missions._();

  static const perDay = 3;

  /// Diamonds for claiming all of today's missions.
  static const bonusDiamonds = 10;

  static List<Mission> roll(math.Random rng) {
    final kinds = [...MissionKind.values]..shuffle(rng);
    return [for (final k in kinds.take(perDay)) Mission(k)];
  }
}
