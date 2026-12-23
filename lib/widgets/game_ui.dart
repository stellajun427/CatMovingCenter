import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../core/models/catalog.dart';
import '../game/cat.dart';
import '../game/furniture.dart';
import '../painters/cat_art.dart';
import '../painters/furniture_art.dart';
import '../core/services/sound.dart';

/// Gold the player has, with how much the cats bring in per minute.
class GoldPill extends StatelessWidget {
  const GoldPill({super.key, required this.gold, this.perMinute});

  final int gold;
  final double? perMinute;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 5, 12, 5),
      decoration: _pillDecoration,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CoinIcon(size: 22),
          const SizedBox(width: 6),
          Text('$gold',
              key: const ValueKey('gold-label'),
              style: const TextStyle(
                  color: Palette.text, fontSize: 17, fontWeight: FontWeight.w900)),
          if (perMinute != null) ...[
            const SizedBox(width: 6),
            Text('+${_fmt(perMinute!)}/분',
                style: const TextStyle(
                    color: Palette.textSoft, fontSize: 12, fontWeight: FontWeight.w800)),
          ],
        ],
      ),
    );
  }

  static String _fmt(double v) =>
      v >= 10 ? v.round().toString() : v.toStringAsFixed(1);
}

final _pillDecoration = BoxDecoration(
  color: Palette.panel,
  borderRadius: BorderRadius.circular(20),
  border: Border.all(color: Palette.outline, width: 2.5),
  boxShadow: const [BoxShadow(color: Color(0x22000000), offset: Offset(0, 3))],
);

/// A round gold coin with a paw.
class CoinIcon extends StatelessWidget {
  const CoinIcon({super.key, this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Palette.yellow,
        shape: BoxShape.circle,
        border: Border.all(color: Palette.outline, width: size * 0.09),
      ),
      child: Icon(Icons.pets_rounded, size: size * 0.55, color: Palette.yellowShadow),
    );
  }
}

/// Star rating, filled up to [stars] out of five.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.stars, this.size = 16});
  final int stars;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 5; i++)
          Icon(i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
              size: size, color: i < stars ? Palette.yellowShadow : Palette.panelBorder),
      ],
    );
  }
}

/// Furniture stars (its upgrade level), in mint so they don't look like a
/// cat's stars.
class FurnitureStars extends StatelessWidget {
  const FurnitureStars({super.key, required this.stars, this.size = 12, this.showEmpty = true});
  final int stars;
  final double size;
  final bool showEmpty;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < (showEmpty ? 5 : stars); i++)
          Icon(i < stars ? Icons.star_rounded : Icons.star_outline_rounded,
              size: size,
              color: i < stars ? Palette.mintShadow : Palette.panelBorder),
      ],
    );
  }
}

/// A purple gem, the diamond currency.
class DiamondIcon extends StatelessWidget {
  const DiamondIcon({super.key, this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _GemPainter());
}

class _GemPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final top = h * 0.16;
    final mid = h * 0.40;
    final outline = Path()
      ..moveTo(w * 0.26, top)
      ..lineTo(w * 0.74, top)
      ..lineTo(w * 0.96, mid)
      ..lineTo(w * 0.5, h * 0.92)
      ..lineTo(w * 0.04, mid)
      ..close();
    canvas.drawPath(outline, Paint()..color = Palette.gem);
    // Facets.
    final crown = Path()
      ..moveTo(w * 0.26, top)
      ..lineTo(w * 0.74, top)
      ..lineTo(w * 0.96, mid)
      ..lineTo(w * 0.04, mid)
      ..close();
    canvas.drawPath(crown, Paint()..color = Palette.gemLight);
    final side = Path()
      ..moveTo(w * 0.5, mid)
      ..lineTo(w * 0.96, mid)
      ..lineTo(w * 0.5, h * 0.92)
      ..close();
    canvas.drawPath(side, Paint()..color = Palette.gemDark.withValues(alpha: 0.55));
    final line = Paint()
      ..color = Palette.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.08
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(outline, line);
    canvas.drawLine(Offset(w * 0.04, mid), Offset(w * 0.96, mid), line..strokeWidth = w * 0.05);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Diamonds owned. Tapping it opens the shop.
class DiamondPill extends StatelessWidget {
  const DiamondPill({super.key, required this.diamonds, this.onTap});
  final int diamonds;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: withClick(onTap),
      child: Container(
        padding: const EdgeInsets.fromLTRB(6, 5, 8, 5),
        decoration: _pillDecoration,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const DiamondIcon(size: 22),
            const SizedBox(width: 5),
            Text('$diamonds',
                key: const ValueKey('diamond-label'),
                style: const TextStyle(
                    color: Palette.text, fontSize: 17, fontWeight: FontWeight.w900)),
            if (onTap != null) ...[
              const SizedBox(width: 4),
              Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(color: Palette.gem, shape: BoxShape.circle),
                child: const Icon(Icons.add_rounded, size: 15, color: Palette.outline),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A cat's face in its own coat colours.
class CatPortrait extends StatelessWidget {
  const CatPortrait({super.key, required this.look, this.size = 56, this.happy = false});
  final CatLook look;
  final double size;
  final bool happy;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _PortraitPainter(look, happy)),
    );
  }
}

class _PortraitPainter extends CustomPainter {
  _PortraitPainter(this.look, this.happy);
  final CatLook look;
  final bool happy;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.shortestSide * 0.34;
    CatArt.drawHead(canvas, Offset(size.width / 2, size.height * 0.58), r,
        face: happy ? CatFace.happy : CatFace.normal, look: look);
  }

  @override
  bool shouldRepaint(covariant _PortraitPainter old) =>
      old.look != look || old.happy != happy;
}

/// A furniture picture that fits in its box.
class FurnitureThumb extends StatelessWidget {
  const FurnitureThumb({super.key, required this.kind});
  final FurnitureKind kind;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: _ThumbPainter(kind), size: Size.infinite);
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.kind);
  final FurnitureKind kind;

  @override
  void paint(Canvas canvas, Size size) {
    FurnitureArt.drawThumbnail(
        canvas, FurnitureSpec.of(kind), (Offset.zero & size).deflate(3));
  }

  @override
  bool shouldRepaint(covariant _ThumbPainter old) => old.kind != kind;
}

/// A small pill with a furniture rarity (일반 / 고급 / 희귀 / 전설).
class RarityTag extends StatelessWidget {
  const RarityTag({super.key, required this.rarity, this.size = 10});
  final Rarity rarity;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.symmetric(horizontal: size * 0.5, vertical: size * 0.1),
        decoration: BoxDecoration(
          color: RarityColors.of(rarity),
          borderRadius: BorderRadius.circular(size),
          border: Border.all(color: RarityColors.dark(rarity), width: 1.2),
        ),
        child: Text(rarity.label,
            style: TextStyle(
                color: Palette.text, fontSize: size, fontWeight: FontWeight.w900, height: 1.2)),
      );
}

/// White card with a chunky outline, used for pop-ups.
class PopCard extends StatelessWidget {
  const PopCard({
    super.key,
    required this.child,
    this.onClose,
    this.width = 340,
    this.closeKey,
  });

  final Widget child;
  final VoidCallback? onClose;
  final double width;
  final Key? closeKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      decoration: BoxDecoration(
        color: Palette.panel,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: Palette.outline, width: 3),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 14, offset: Offset(0, 6))],
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          child,
          if (onClose != null)
            Positioned(
              right: -8,
              top: -8,
              child: GestureDetector(
                key: closeKey,
                behavior: HitTestBehavior.opaque,
                onTap: withClick(onClose),
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                    border: Border.all(color: Palette.outline, width: 2),
                  ),
                  child: const Icon(Icons.close_rounded, size: 18, color: Palette.text),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A small rounded button with an icon and a label.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.leading,
    this.color = Palette.yellow,
    this.enabled = true,
    this.big = false,
  });

  final String label;
  final IconData? icon;

  /// Drawn in place of [icon], such as a coin before a price.
  final Widget? leading;
  final VoidCallback onTap;
  final Color color;
  final bool enabled;
  final bool big;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: withClick(enabled ? onTap : null),
      child: Opacity(
        opacity: enabled ? 1 : 0.45,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: big ? 20 : 12, vertical: big ? 12 : 7),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(big ? 22 : 16),
            border: Border.all(color: Palette.outline, width: 2.5),
            boxShadow: const [BoxShadow(color: Color(0x33000000), offset: Offset(0, 3))],
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: 5),
              ] else if (icon != null) ...[
                Icon(icon, size: big ? 22 : 17, color: Palette.text),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        color: Palette.text,
                        fontSize: big ? 18 : 13.5,
                        fontWeight: FontWeight.w900)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Dimmed background behind a pop-up; tapping it closes the pop-up.
class Scrim extends StatelessWidget {
  const Scrim({super.key, this.onTap, this.opacity = 0.32});
  final VoidCallback? onTap;
  final double opacity;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: ColoredBox(color: Palette.outline.withValues(alpha: opacity)),
    );
  }
}

/// Text style helper.
TextStyle gameText(double size, {Color color = Palette.text, FontWeight weight = FontWeight.w800}) =>
    TextStyle(color: color, fontSize: size, fontWeight: weight);

/// A round button with one icon (back, pause...).
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.color = Palette.panel,
    this.size = 42,
  });

  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: withClick(onTap),
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: Palette.outline, width: 2.5),
          boxShadow: const [BoxShadow(color: Color(0x22000000), offset: Offset(0, 3))],
        ),
        child: Icon(icon, color: Palette.text, size: size * 0.55),
      ),
    );
  }
}

/// Title row at the top of a full page: back button, title, and an optional
/// widget on the right.
class PageTopBar extends StatelessWidget {
  const PageTopBar({super.key, required this.title, required this.onBack, this.trailing});

  final String title;
  final VoidCallback onBack;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
      child: Row(
        children: [
          RoundIconButton(
            key: const ValueKey('back'),
            icon: Icons.arrow_back_rounded,
            onTap: onBack,
          ),
          const SizedBox(width: 10),
          Text(title, style: gameText(22, weight: FontWeight.w900)),
          const SizedBox(width: 8),
          Expanded(
            child: Align(
              alignment: Alignment.centerRight,
              child: trailing == null
                  ? null
                  : FittedBox(fit: BoxFit.scaleDown, child: trailing),
            ),
          ),
        ],
      ),
    );
  }
}
