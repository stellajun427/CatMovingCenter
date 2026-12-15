import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import 'chunky_button.dart';

/// Bottom navigation: 가구 (25%) · 이사 시작! (50%) · 상점 (25%).
class BottomNav extends StatelessWidget {
  const BottomNav({
    super.key,
    required this.onFurniture,
    required this.onMove,
    required this.onShop,
    this.furnitureOpen = false,
  });

  static const height = 92.0;

  final VoidCallback onFurniture;
  final VoidCallback onMove;
  final VoidCallback onShop;
  final bool furnitureOpen;

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(10, 12, 10, 10 + bottomInset),
      decoration: const BoxDecoration(
        color: Palette.navBar,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: Palette.outline, width: 2.5)),
        boxShadow: [BoxShadow(color: Color(0x22000000), blurRadius: 10, offset: Offset(0, -2))],
      ),
      child: SizedBox(
        height: height - 22,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 1,
              child: ChunkyButton(
                key: const ValueKey('nav-furniture'),
                color: Palette.mint,
                shadow: Palette.mintShadow,
                active: furnitureOpen,
                onTap: onFurniture,
                child: _NavLabel(
                  icon: furnitureOpen ? Icons.close_rounded : Icons.chair_rounded,
                  label: furnitureOpen ? '닫기' : '가구',
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: ChunkyButton(
                key: const ValueKey('nav-move'),
                color: Palette.yellow,
                shadow: Palette.yellowShadow,
                radius: 26,
                onTap: onMove,
                child: const _NavLabel(
                  icon: Icons.local_shipping_rounded,
                  label: '이사 시작!',
                  big: true,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 1,
              child: ChunkyButton(
                key: const ValueKey('nav-shop'),
                color: Palette.pink,
                shadow: Palette.pinkShadow,
                onTap: onShop,
                child: const _NavLabel(icon: Icons.storefront_rounded, label: '상점'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavLabel extends StatelessWidget {
  const _NavLabel({required this.icon, required this.label, this.big = false});

  final IconData icon;
  final String label;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      style: TextStyle(
        color: Palette.text,
        fontSize: big ? 21 : 14,
        fontWeight: FontWeight.w900,
        letterSpacing: big ? 0.5 : 0,
      ),
    );
    if (big) {
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: Palette.text, size: 30),
              const SizedBox(width: 8),
              text,
            ],
          ),
        ),
      );
    }
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, color: Palette.text, size: 26),
          const SizedBox(height: 1),
          text,
        ],
      ),
    );
  }
}
