import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../core/korean.dart';
import '../game/furniture.dart';
import '../game/room.dart';
import 'game_ui.dart';

typedef KindDrag = void Function(FurnitureKind kind, Offset global);

/// The 가구 tab: every furniture kind, how many are left to place and its
/// level. Drag a card into the house to place it; tap it for details.
class FurniturePanel extends StatelessWidget {
  const FurniturePanel({
    super.key,
    required this.room,
    required this.levelOf,
    this.upgradeLeftOf,
    required this.onTapItem,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  static const height = 268.0;

  /// How far the panel tucks under the nav bar. The content keeps clear of it.
  static const navOverlap = 26.0;

  final Room room;
  final int Function(FurnitureKind kind) levelOf;

  /// Time left on this furniture's upgrade, or null when it isn't upgrading.
  final Duration? Function(FurnitureKind kind)? upgradeLeftOf;
  final void Function(FurnitureKind kind) onTapItem;
  final KindDrag onDragStart;
  final KindDrag onDragUpdate;
  final void Function(FurnitureKind kind) onDragEnd;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 14 + navOverlap),
      decoration: BoxDecoration(
        color: Palette.panel,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: Palette.outline, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.chair_rounded, color: Palette.text, size: 20),
              SizedBox(width: 6),
              Text('가구',
                  style: TextStyle(
                      color: Palette.text, fontSize: 17, fontWeight: FontWeight.w900)),
              SizedBox(width: 10),
              Expanded(
                child: Text(
                  '끌어서 놓기 · 눌러서 강화 · 놓은 가구를 끌면 옮겨요',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Palette.textSoft, fontSize: 11, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              const gap = 6.0;
              final w = (c.maxWidth - gap * 3) / 4;
              final h = (c.maxHeight - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final kind in FurnitureKind.values)
                    SizedBox(
                      width: w,
                      height: h,
                      child: _FurnitureCard(
                        kind: kind,
                        available: room.available(kind),
                        owned: room.owned(kind),
                        level: levelOf(kind),
                        upgradeLeft: upgradeLeftOf?.call(kind),
                        onTap: () => onTapItem(kind),
                        onDragStart: (p) => onDragStart(kind, p),
                        onDragUpdate: (p) => onDragUpdate(kind, p),
                        onDragEnd: () => onDragEnd(kind),
                      ),
                    ),
                ],
              );
            }),
          ),
        ],
      ),
    );
  }
}

class _FurnitureCard extends StatelessWidget {
  const _FurnitureCard({
    required this.kind,
    required this.available,
    required this.owned,
    required this.level,
    this.upgradeLeft,
    required this.onTap,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final FurnitureKind kind;
  final int available;
  final int owned;
  final int level;
  final Duration? upgradeLeft;
  final VoidCallback onTap;
  final ValueChanged<Offset> onDragStart;
  final ValueChanged<Offset> onDragUpdate;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final canDrag = available > 0;
    final info = FurnitureInfo.of(kind);
    return GestureDetector(
      key: ValueKey('card-${kind.name}'),
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onTap: onTap,
      onPanStart: canDrag ? (d) => onDragStart(d.globalPosition) : null,
      onPanUpdate: canDrag ? (d) => onDragUpdate(d.globalPosition) : null,
      onPanEnd: canDrag ? (_) => onDragEnd() : null,
      onPanCancel: canDrag ? onDragEnd : null,
      child: Opacity(
        opacity: owned > 0 ? 1 : 0.45,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Palette.panelBorder, width: 2),
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 14, 4, 3),
                child: Column(
                  children: [
                    Expanded(child: FurnitureThumb(kind: kind)),
                    FurnitureStars(
                        key: ValueKey('card-stars-${kind.name}'), stars: level, size: 9.5),
                    Text(
                      info.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Palette.text, fontSize: 10.5, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              if (upgradeLeft != null)
                Positioned(
                  left: 3,
                  top: 3,
                  child: Container(
                    key: ValueKey('card-upgrading-${kind.name}'),
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                    decoration: BoxDecoration(
                      color: Palette.mint,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.hourglass_bottom_rounded, size: 10, color: Palette.text),
                        Text(formatLeft(upgradeLeft!),
                            style: const TextStyle(
                                color: Palette.text, fontSize: 9.5, fontWeight: FontWeight.w900)),
                      ],
                    ),
                  ),
                ),
              Positioned(
                right: 3,
                top: 3,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                  decoration: BoxDecoration(
                    color: canDrag ? Palette.yellow : Palette.panelBorder,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    owned == 0 ? '없음' : (canDrag ? '×$available' : '배치됨'),
                    style: const TextStyle(
                        color: Palette.text, fontSize: 10, fontWeight: FontWeight.w900),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
