import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../game/furniture.dart';
import '../game/room.dart';
import '../painters/furniture_art.dart';

typedef SpecDrag = void Function(FurnitureSpec spec, Offset global);

/// The 가구 tab: an inventory of sample furniture to drag into the house.
class FurniturePanel extends StatelessWidget {
  const FurniturePanel({
    super.key,
    required this.room,
    required this.onTapItem,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  static const height = 254.0;

  /// How far the panel tucks under the nav bar. The content keeps clear of it.
  static const navOverlap = 26.0;

  final Room room;
  final void Function(FurnitureSpec spec) onTapItem;
  final SpecDrag onDragStart;
  final SpecDrag onDragUpdate;
  final void Function(FurnitureSpec spec) onDragEnd;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 18 + navOverlap),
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
                  '끌어서 집에 놓아요 · 놓은 가구를 끌면 옮겨요',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      color: Palette.textSoft, fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              const gap = 8.0;
              final w = (c.maxWidth - gap * 2) / 3;
              final h = (c.maxHeight - gap) / 2;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final spec in FurnitureSpec.all)
                    SizedBox(
                      width: w,
                      height: h,
                      child: _FurnitureCard(
                        spec: spec,
                        available: room.available(spec.kind),
                        owned: room.owned(spec.kind),
                        onTap: () => onTapItem(spec),
                        onDragStart: (p) => onDragStart(spec, p),
                        onDragUpdate: (p) => onDragUpdate(spec, p),
                        onDragEnd: () => onDragEnd(spec),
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
    required this.spec,
    required this.available,
    required this.owned,
    required this.onTap,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
  });

  final FurnitureSpec spec;
  final int available;
  final int owned;
  final VoidCallback onTap;
  final ValueChanged<Offset> onDragStart;
  final ValueChanged<Offset> onDragUpdate;
  final VoidCallback onDragEnd;

  @override
  Widget build(BuildContext context) {
    final enabled = available > 0;
    return GestureDetector(
      key: ValueKey('card-${spec.kind.name}'),
      behavior: HitTestBehavior.opaque,
      dragStartBehavior: DragStartBehavior.down,
      onTap: enabled ? onTap : null,
      onPanStart: enabled ? (d) => onDragStart(d.globalPosition) : null,
      onPanUpdate: enabled ? (d) => onDragUpdate(d.globalPosition) : null,
      onPanEnd: enabled ? (_) => onDragEnd() : null,
      onPanCancel: enabled ? onDragEnd : null,
      child: Opacity(
        opacity: enabled ? 1 : 0.5,
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Palette.panelBorder, width: 2),
          ),
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 4),
                child: Column(
                  children: [
                    Expanded(
                      child: CustomPaint(
                        painter: _ThumbPainter(spec),
                        size: Size.infinite,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      spec.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Palette.text, fontSize: 12, fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              Positioned(
                right: 4,
                top: 4,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                    color: enabled ? Palette.yellow : Palette.panelBorder,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    enabled ? '×$available' : '배치됨',
                    style: const TextStyle(
                        color: Palette.text, fontSize: 10.5, fontWeight: FontWeight.w900),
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

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.spec);
  final FurnitureSpec spec;

  @override
  void paint(Canvas canvas, Size size) {
    FurnitureArt.drawThumbnail(canvas, spec, (Offset.zero & size).deflate(4));
  }

  @override
  bool shouldRepaint(covariant _ThumbPainter old) => old.spec != spec;
}
