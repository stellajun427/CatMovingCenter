import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../painters/cat_art.dart';
import '../game/cat.dart';
import '../widgets/chunky_button.dart';

/// Placeholder for screens that are not built yet (이사 시작!, 상점).
class PlaceholderScreen extends StatelessWidget {
  const PlaceholderScreen({
    super.key,
    required this.title,
    required this.message,
    required this.icon,
    required this.color,
    required this.shadow,
  });

  const PlaceholderScreen.move({super.key})
      : title = '이사 시작!',
        message = '이사 트럭이 출발 준비 중이에요.\n곧 손님 고양이들의 짐을 옮기러 떠나요!',
        icon = Icons.local_shipping_rounded,
        color = Palette.yellow,
        shadow = Palette.yellowShadow;

  const PlaceholderScreen.shop({super.key})
      : title = '상점',
        message = '상점 고양이가 물건을 정리하고 있어요.\n조금만 기다려 주세요!',
        icon = Icons.storefront_rounded,
        color = Palette.pink,
        shadow = Palette.pinkShadow;

  final String title;
  final String message;
  final IconData icon;
  final Color color;
  final Color shadow;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Palette.skyBottom,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: SizedBox(
                  width: 56,
                  height: 52,
                  child: ChunkyButton(
                    key: const ValueKey('back'),
                    color: Colors.white,
                    shadow: Palette.panelBorder,
                    radius: 16,
                    depth: 5,
                    onTap: () => Navigator.of(context).pop(),
                    child: const Icon(Icons.arrow_back_rounded, color: Palette.text),
                  ),
                ),
              ),
              const Spacer(),
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.outline, width: 3),
                ),
                child: Icon(icon, size: 60, color: Palette.text),
              ),
              const SizedBox(height: 20),
              Text(title,
                  style: const TextStyle(
                      color: Palette.text, fontSize: 30, fontWeight: FontWeight.w900)),
              const SizedBox(height: 10),
              Text(message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Palette.textSoft, fontSize: 16, height: 1.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 24),
              SizedBox(
                width: 120,
                height: 110,
                child: CustomPaint(painter: _SittingCat()),
              ),
              const Spacer(flex: 2),
            ],
          ),
        ),
      ),
    );
  }
}

class _SittingCat extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    CatArt.draw(canvas,
        anchor: Offset(size.width / 2, size.height - 4),
        size: size.height * 0.95,
        pose: CatPose.sit);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
