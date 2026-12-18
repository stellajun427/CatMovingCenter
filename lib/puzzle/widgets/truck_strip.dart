import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../app/palette.dart';
import '../../core/models/catalog.dart';
import '../../game/cat.dart';
import '../../painters/cat_art.dart';
import '../../widgets/game_ui.dart';

/// The moving truck shown above the board on tall screens. Each piece of
/// furniture that reaches the guide line is loaded onto it.
class TruckStrip extends StatelessWidget {
  const TruckStrip({
    super.key,
    required this.loaded,
    this.extra = 0,
    required this.slots,
    required this.breed,
  });

  final List<FurnitureKind> loaded;

  /// Extra pieces loaded after the clear, shown as "+N".
  final int extra;
  final int slots;
  final CatBreed breed;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, box) {
      final h = math.min(box.maxHeight, 120.0);
      final w = math.max(0.0, math.min(h * 2.6, box.maxWidth - 16));
      final truckH = w / 2.6;
      return Align(
        alignment: Alignment.bottomCenter,
        child: TweenAnimationBuilder<double>(
          // A small hop each time something is loaded.
          key: ValueKey(loaded.length + extra),
          tween: Tween(begin: 1, end: 0),
          duration: const Duration(milliseconds: 420),
          curve: Curves.easeOut,
          builder: (context, t, child) => Transform.translate(
            offset: Offset(0, -10 * t * (1 - t) * 4),
            child: child,
          ),
          child: SizedBox(
            key: const ValueKey('truck'),
            width: w,
            height: truckH,
            child: Stack(
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _TruckPainter(breed: breed)),
                ),
                // Cargo slots sit on the box part of the truck.
                Positioned(
                  left: w * 0.05,
                  top: truckH * 0.12,
                  width: w * 0.58,
                  height: truckH * 0.56,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < slots; i++)
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.all(truckH * 0.035),
                            child: i < loaded.length
                                ? FurnitureThumb(kind: loaded[i])
                                : CustomPaint(painter: _EmptySlotPainter()),
                          ),
                        ),
                    ],
                  ),
                ),
                if (extra > 0)
                  Positioned(
                    left: w * 0.5,
                    top: 0,
                    child: Container(
                      key: const ValueKey('truck-extra'),
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Palette.mint,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Palette.outline, width: 2),
                      ),
                      child: Text('+$extra', style: gameText(14, weight: FontWeight.w900)),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    });
  }
}

class _EmptySlotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final r = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.shortestSide * 0.18),
    );
    canvas.drawRRect(r, Paint()..color = const Color(0x22B97F48));
    final dash = Paint()
      ..color = const Color(0x66B97F48)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final path = Path()..addRRect(r.deflate(2));
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        canvas.drawPath(m.extractPath(d, d + 5), dash);
        d += 9;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TruckPainter extends CustomPainter {
  _TruckPainter({required this.breed});
  final CatBreed breed;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final line = Paint()
      ..color = Palette.outline
      ..style = PaintingStyle.stroke
      ..strokeWidth = (h * 0.03).clamp(2.0, 3.5)
      ..strokeJoin = StrokeJoin.round;

    // Shadow on the road.
    canvas.drawOval(
      Rect.fromLTWH(w * 0.04, h * 0.86, w * 0.92, h * 0.12),
      Paint()..color = const Color(0x22000000),
    );

    // Cargo box.
    final box = RRect.fromRectAndRadius(
      Rect.fromLTWH(w * 0.02, h * 0.04, w * 0.64, h * 0.70),
      Radius.circular(h * 0.10),
    );
    canvas.drawRRect(box, Paint()..color = Palette.wallOutside);
    // A soft stripe along the bottom of the box.
    canvas.save();
    canvas.clipRRect(box);
    canvas.drawRect(
      Rect.fromLTWH(w * 0.02, h * 0.62, w * 0.64, h * 0.12),
      Paint()..color = Palette.mint,
    );
    canvas.restore();
    canvas.drawRRect(box, line);

    // Cab with a sloped front.
    final cab = Path()
      ..moveTo(w * 0.68, h * 0.74)
      ..lineTo(w * 0.68, h * 0.18)
      ..quadraticBezierTo(w * 0.68, h * 0.12, w * 0.74, h * 0.12)
      ..lineTo(w * 0.84, h * 0.12)
      ..quadraticBezierTo(w * 0.88, h * 0.12, w * 0.90, h * 0.18)
      ..lineTo(w * 0.97, h * 0.42)
      ..quadraticBezierTo(w * 0.985, h * 0.46, w * 0.985, h * 0.52)
      ..lineTo(w * 0.985, h * 0.68)
      ..quadraticBezierTo(w * 0.985, h * 0.74, w * 0.95, h * 0.74)
      ..close();
    canvas.drawPath(cab, Paint()..color = Palette.roof);
    canvas.drawPath(cab, line);

    // Window with the driver.
    final win = Path()
      ..moveTo(w * 0.73, h * 0.44)
      ..lineTo(w * 0.73, h * 0.22)
      ..lineTo(w * 0.85, h * 0.22)
      ..lineTo(w * 0.915, h * 0.44)
      ..close();
    canvas.drawPath(win, Paint()..color = Palette.windowSky);
    canvas.save();
    canvas.clipPath(win);
    CatArt.drawHead(canvas, Offset(w * 0.80, h * 0.41), h * 0.15,
        face: CatFace.happy, look: CatLook.of(breed));
    canvas.restore();
    canvas.drawPath(win, line);

    // Headlight and bumper.
    canvas.drawCircle(Offset(w * 0.955, h * 0.56), h * 0.035,
        Paint()..color = Palette.yellow);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.90, h * 0.69, w * 0.095, h * 0.07),
        Radius.circular(h * 0.03),
      ),
      Paint()..color = Palette.panelBorder,
    );

    // Wheels.
    for (final x in [w * 0.17, w * 0.50, w * 0.84]) {
      final c = Offset(x, h * 0.78);
      canvas.drawCircle(c, h * 0.13, Paint()..color = Palette.outline);
      canvas.drawCircle(c, h * 0.055, Paint()..color = Palette.panel);
    }
  }

  @override
  bool shouldRepaint(covariant _TruckPainter oldDelegate) =>
      oldDelegate.breed != breed;
}
