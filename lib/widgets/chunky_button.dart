import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../core/services/sound.dart';

/// A soft, chunky "3D" button that squishes when pressed.
class ChunkyButton extends StatefulWidget {
  const ChunkyButton({
    super.key,
    required this.color,
    required this.shadow,
    required this.child,
    required this.onTap,
    this.active = false,
    this.radius = 22,
    this.depth = 6,
  });

  final Color color;
  final Color shadow;
  final Widget child;
  final VoidCallback onTap;
  final bool active;
  final double radius;
  final double depth;

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final pressed = _down || widget.active;
    final d = widget.depth;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => setState(() => _down = true),
      onTapCancel: () => setState(() => _down = false),
      onTapUp: (_) {
        setState(() => _down = false);
        Sound.click();
        widget.onTap();
      },
      child: AnimatedScale(
        scale: _down ? 0.95 : 1,
        duration: const Duration(milliseconds: 90),
        child: Stack(
          children: [
            Positioned.fill(
              top: d,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: widget.shadow,
                  borderRadius: BorderRadius.circular(widget.radius),
                  border: Border.all(color: Palette.outline, width: 2.5),
                ),
              ),
            ),
            AnimatedPadding(
              duration: const Duration(milliseconds: 90),
              padding: EdgeInsets.only(top: pressed ? d * 0.7 : 0, bottom: pressed ? 0 : d * 0.7),
              child: Container(
                decoration: BoxDecoration(
                  color: widget.color,
                  borderRadius: BorderRadius.circular(widget.radius),
                  border: Border.all(color: Palette.outline, width: 2.5),
                ),
                child: Stack(
                  children: [
                    // Glossy highlight.
                    Positioned(
                      left: 10,
                      right: 10,
                      top: 5,
                      child: Container(
                        height: 6,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.45),
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                    ),
                    Center(child: widget.child),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
