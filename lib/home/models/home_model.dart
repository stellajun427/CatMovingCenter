import '../../game/furniture.dart';

/// What the finger is dragging in the house.
enum HomeDrag { none, cat, move, add }

/// What one piece of furniture does in the house right now, for the detail
/// card in the 가구 tab.
class FurnitureDetail {
  const FurnitureDetail({
    required this.kind,
    required this.level,
    required this.owned,
    required this.placed,
    required this.comfort,
    required this.luck,
    required this.nextLevel,
    required this.copiesNeeded,
    required this.goldNeeded,
    required this.canUpgrade,
    this.upgradeTime = Duration.zero,
    this.upgradeLeft,
    this.speedUpCost,
    this.busyWith,
  });

  final FurnitureKind kind;
  final int level;
  final int owned;
  final int placed;

  /// Comfort and luck one placed piece gives at this level.
  final double comfort;
  final int luck;

  /// Null at the top level.
  final int? nextLevel;
  final int copiesNeeded;
  final int goldNeeded;
  final bool canUpgrade;

  /// How long the next upgrade takes.
  final Duration upgradeTime;

  /// Time left while this furniture is being upgraded, else null.
  final Duration? upgradeLeft;

  /// Diamonds to finish now (0 = free), while upgrading.
  final int? speedUpCost;

  /// Another furniture being upgraded right now (only one at a time).
  final FurnitureKind? busyWith;

  bool get upgrading => upgradeLeft != null;

  int get available => owned - placed;
}
