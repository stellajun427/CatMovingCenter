import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/game_scope.dart';
import '../../app/pages.dart';
import '../../app/palette.dart';
import '../../game/cat.dart';
import '../../painters/cat_art.dart';
import '../../painters/scenery_art.dart';
import '../controllers/main_controller.dart';
import '../../core/services/sound.dart';

/// 메인 페이지: logo and a cat peeking out of a moving box. Tap to start.
class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> with SingleTickerProviderStateMixin {
  final MainController _controller = MainController();
  Ticker? _ticker;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ticker == null && GameScope.read(context).runTimers) {
      _ticker = createTicker(_controller.tick)..start();
    }
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _controller.dispose();
    super.dispose();
  }

  void _start() {
    if (_controller.requestStart()) AppNav.toHome(context);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) => _build(context, _controller.time, _controller.blink),
    );
  }

  Widget _build(BuildContext context, double time, double blink) {
    return Scaffold(
      body: GestureDetector(
        key: const ValueKey('title-tap'),
        behavior: HitTestBehavior.opaque,
        onTap: withClick(_start),
        child: Stack(
          fit: StackFit.expand,
          children: [
            Positioned.fill(child: CustomPaint(painter: _TitlePainter(time))),
            SafeArea(
              child: Column(
                children: [
                  const Spacer(flex: 2),
                  Transform.rotate(
                    angle: math.sin(time * 1.5) * 0.02,
                    child: const _Logo(),
                  ),
                  const Spacer(flex: 5),
                  Opacity(
                    opacity: 0.45 + blink * 0.55,
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.85),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(color: Palette.outline, width: 2.5),
                      ),
                      child: const Text('화면을 터치해서 시작',
                          style: TextStyle(
                              color: Palette.text, fontSize: 17, fontWeight: FontWeight.w900)),
                    ),
                  ),
                  const SizedBox(height: 48),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    Widget outlined(String text, double size, Color fill) => Stack(
          children: [
            Text(text,
                style: TextStyle(
                  fontSize: size,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1,
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = size * 0.2
                    ..strokeJoin = StrokeJoin.round
                    ..color = Palette.outline,
                )),
            Text(text,
                style: TextStyle(
                    fontSize: size, fontWeight: FontWeight.w900, letterSpacing: 1, color: fill)),
          ],
        );
    return Column(
      children: [
        outlined('고양이', 46, Palette.catFur),
        const SizedBox(height: 2),
        outlined('이삿짐센터', 50, Palette.yellow),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          decoration: BoxDecoration(
            color: Palette.roof,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Palette.outline, width: 2),
          ),
          child: const Text('CAT MOVING CENTER',
              style: TextStyle(
                  color: Colors.white, fontSize: 12, fontWeight: FontWeight.w900, letterSpacing: 2)),
        ),
      ],
    );
  }
}

class _TitlePainter extends CustomPainter {
  _TitlePainter(this.time);
  final double time;

  @override
  void paint(Canvas canvas, Size size) {
    SceneryArt.draw(canvas, size, time, horizon: 0.66);

    // A moving box with a cat peeking out.
    final w = math.min(size.width * 0.5, 230.0);
    final boxRect = Rect.fromCenter(
        center: Offset(size.width / 2, size.height * 0.66), width: w, height: w * 0.62);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeJoin = StrokeJoin.round
      ..color = Palette.outline;

    // Shadow.
    canvas.drawOval(
        Rect.fromCenter(center: boxRect.bottomCenter + const Offset(0, 4), width: w * 1.15, height: w * 0.12),
        Paint()..color = const Color(0x26000000));

    // Back flaps.
    final flapBack = Path()
      ..moveTo(boxRect.left + w * 0.06, boxRect.top)
      ..lineTo(boxRect.left + w * 0.16, boxRect.top - w * 0.12)
      ..lineTo(boxRect.right - w * 0.16, boxRect.top - w * 0.12)
      ..lineTo(boxRect.right - w * 0.06, boxRect.top)
      ..close();
    canvas.drawPath(flapBack, Paint()..color = const Color(0xFFD39C62));
    canvas.drawPath(flapBack, line);

    // Cat peeking (bobbing up and down).
    final peek = (math.sin(time * 2.2) + 1) / 2;
    final headR = w * 0.24;
    final headC = Offset(boxRect.center.dx + math.sin(time * 1.1) * w * 0.05,
        boxRect.top - headR * 0.25 - peek * headR * 0.35);
    canvas.save();
    canvas.clipRect(Rect.fromLTRB(0, 0, size.width, boxRect.top + 2));
    final face = (time % 4) < 0.15 ? CatFace.blink : CatFace.normal;
    CatArt.drawHead(canvas, headC, headR, face: face, tilt: math.sin(time * 1.3) * 0.1);
    canvas.restore();
    // Paws on the rim.
    for (final side in [-1.0, 1.0]) {
      final paw = Rect.fromCenter(
          center: Offset(headC.dx + side * headR * 0.75, boxRect.top + 2), width: headR * 0.42, height: headR * 0.3);
      canvas.drawOval(paw, Paint()..color = Palette.catFur);
      canvas.drawOval(paw, line);
    }

    // Box front.
    final front = RRect.fromRectAndRadius(boxRect, const Radius.circular(10));
    canvas.drawRRect(front, Paint()..color = Palette.chimney);
    canvas.drawRRect(front, line);
    // Tape.
    canvas.drawRect(
        Rect.fromCenter(center: boxRect.center, width: w * 0.16, height: boxRect.height),
        Paint()..color = const Color(0xFFF5D7A8));
    canvas.drawLine(Offset(boxRect.center.dx - w * 0.08, boxRect.top),
        Offset(boxRect.center.dx - w * 0.08, boxRect.bottom), line..strokeWidth = 1.5);
    canvas.drawLine(Offset(boxRect.center.dx + w * 0.08, boxRect.top),
        Offset(boxRect.center.dx + w * 0.08, boxRect.bottom), line);
    line.strokeWidth = 3;
    // Label with a paw.
    final label = Rect.fromCenter(
        center: Offset(boxRect.left + w * 0.24, boxRect.center.dy + w * 0.04), width: w * 0.24, height: w * 0.16);
    canvas.drawRRect(RRect.fromRectAndRadius(label, const Radius.circular(6)), Paint()..color = Colors.white);
    canvas.drawRRect(RRect.fromRectAndRadius(label, const Radius.circular(6)), line..strokeWidth = 2);
    final pawP = Paint()..color = Palette.roofDark;
    canvas.drawOval(Rect.fromCenter(center: label.center + Offset(0, w * 0.015), width: w * 0.07, height: w * 0.05), pawP);
    for (final t in [-1.0, 0.0, 1.0]) {
      canvas.drawCircle(label.center + Offset(t * w * 0.035, -w * 0.035), w * 0.012, pawP);
    }
    // Front flaps hanging open.
    line.strokeWidth = 3;
    for (final side in [-1.0, 1.0]) {
      final x0 = side < 0 ? boxRect.left : boxRect.right;
      final flap = Path()
        ..moveTo(x0, boxRect.top)
        ..lineTo(x0 + side * w * 0.2, boxRect.top - w * 0.04)
        ..lineTo(x0 + side * w * 0.14, boxRect.top + w * 0.13)
        ..lineTo(x0, boxRect.top + w * 0.12)
        ..close();
      canvas.drawPath(flap, Paint()..color = const Color(0xFFDCA66C));
      canvas.drawPath(flap, line);
    }
  }

  @override
  bool shouldRepaint(covariant _TitlePainter old) => old.time != time;
}
