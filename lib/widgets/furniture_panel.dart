import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../core/korean.dart';
import '../game/furniture.dart';
import '../game/room.dart';
import 'game_ui.dart';
import '../core/services/sound.dart';

typedef KindDrag = void Function(FurnitureKind kind, Offset global);

/// The 가구 tab: every furniture kind, how many are left to place and its
/// level, one rarity at a time. Drag a card into the house to place it;
/// tap it for details.
class FurniturePanel extends StatefulWidget {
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
  State<FurniturePanel> createState() => _FurniturePanelState();
}

class _FurniturePanelState extends State<FurniturePanel> {
  Rarity _tab = Rarity.common;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    final room = w.room;
    int ownedOf(Rarity r) => FurnitureKindRarity.commons
        .where((k) => room.owned(k.withRarity(r)) > 0)
        .length;
    return Container(
      height: FurniturePanel.height,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 14 + FurniturePanel.navOverlap),
      decoration: BoxDecoration(
        color: Palette.panel,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: Palette.outline, width: 2.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.chair_rounded, color: Palette.text, size: 20),
              const SizedBox(width: 4),
              const Text('가구',
                  style: TextStyle(
                      color: Palette.text, fontSize: 17, fontWeight: FontWeight.w900)),
              const SizedBox(width: 8),
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerRight,
                  child: Row(
                    children: [
                      for (final r in Rarity.values)
                        Padding(
                          padding: const EdgeInsets.only(left: 4),
                          child: _RarityTab(
                            key: ValueKey('rarity-tab-${r.name}'),
                            rarity: r,
                            owned: ownedOf(r),
                            selected: r == _tab,
                            onTap: () => setState(() => _tab = r),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              const gap = 6.0;
              final cw = (c.maxWidth - gap * 3) / 4;
              final ch = (c.maxHeight - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final kind in FurnitureKindRarity.commons.map((k) => k.withRarity(_tab)))
                    SizedBox(
                      width: cw,
                      height: ch,
                      child: _FurnitureCard(
                        kind: kind,
                        available: room.available(kind),
                        owned: room.owned(kind),
                        level: w.levelOf(kind),
                        upgradeLeft: w.upgradeLeftOf?.call(kind),
                        onTap: () => w.onTapItem(kind),
                        onDragStart: (p) => w.onDragStart(kind, p),
                        onDragUpdate: (p) => w.onDragUpdate(kind, p),
                        onDragEnd: () => w.onDragEnd(kind),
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
            border: Border.all(
                color: kind.rarity == Rarity.common
                    ? Palette.panelBorder
                    : RarityColors.of(kind.rarity),
                width: kind.rarity == Rarity.common ? 2 : 3),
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

/// One rarity button over the furniture cards, with how many of its 8
/// shapes are owned.
class _RarityTab extends StatelessWidget {
  const _RarityTab({
    super.key,
    required this.rarity,
    required this.owned,
    required this.selected,
    required this.onTap,
  });

  final Rarity rarity;
  final int owned;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: withClick(onTap),
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
          decoration: BoxDecoration(
            color: selected ? RarityColors.of(rarity) : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
                color: selected ? Palette.outline : RarityColors.dark(rarity), width: 1.6),
          ),
          child: Text('${rarity.label} $owned',
              style: const TextStyle(
                  color: Palette.text, fontSize: 11.5, fontWeight: FontWeight.w900)),
        ),
      );
}
