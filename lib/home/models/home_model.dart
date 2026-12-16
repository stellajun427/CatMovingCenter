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

  int get available => owned - placed;
}
