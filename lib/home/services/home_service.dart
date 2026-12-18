import '../../core/models/economy.dart';
import '../../core/models/save_data.dart';
import '../../core/services/game_service.dart';
import '../../game/furniture.dart';
import '../models/home_model.dart';

/// Works out the numbers shown in the house (no Flutter here).
class HomeService {
  HomeService({GameService? game}) : _game = game ?? GameService();

  final GameService _game;

  FurnitureDetail detail(SaveData s, FurnitureKind kind, int nowMillis) {
    final level = s.levels[kind]!;
    final next = level >= Economy.maxFurnitureLevel ? null : level + 1;
    final mine = s.upgradeKind == kind;
    return FurnitureDetail(
      kind: kind,
      level: level,
      owned: s.counts[kind]!,
      placed: s.placed.where((p) => p.kind == kind).length,
      comfort: Economy.comfort(kind, level),
      luck: Economy.luck(kind, level),
      nextLevel: next,
      copiesNeeded: next == null ? 0 : Economy.copiesForLevel(next),
      goldNeeded: next == null ? 0 : Economy.upgradeCost(kind, next),
      canUpgrade: _game.upgradeBlock(s, kind) == UpgradeBlock.none,
      upgradeTime:
          next == null ? Duration.zero : Economy.upgradeTime(kind, next),
      upgradeLeft: mine ? _game.upgradeLeft(s, nowMillis) : null,
      speedUpCost: mine ? _game.speedUpCost(s, nowMillis) : null,
      busyWith: mine ? null : s.upgradeKind,
    );
  }

  /// Gold-per-minute bonus from comfort, in percent.
  int bonusPercent(double comfort) => (comfort * 5).round();
}
