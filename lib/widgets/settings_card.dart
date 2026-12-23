import 'package:material_ui/material_ui.dart';

import '../app/palette.dart';
import '../core/controllers/game_controller.dart';
import '../core/services/sound.dart';
import 'game_ui.dart';

/// Settings: sound effects on/off and how loud, vibration on/off, and the
/// game's version.
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.game, required this.onClose});

  final GameController game;
  final VoidCallback onClose;

  static const version = '1.0.0';

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: game,
      builder: (context, _) {
        final on = game.soundOn;
        return PopCard(
          key: const ValueKey('settings-card'),
          width: 320,
          onClose: onClose,
          closeKey: const ValueKey('settings-close'),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('설정', textAlign: TextAlign.center, style: gameText(20, weight: FontWeight.w900)),
              const SizedBox(height: 14),
              _Row(
                icon: on ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                label: '효과음',
                child: _Toggle(
                  key: const ValueKey('settings-sound'),
                  on: on,
                  onChanged: (v) {
                    game.setSoundOn(v);
                    if (v) Sound.click();
                  },
                ),
              ),
              const SizedBox(height: 6),
              Opacity(
                opacity: on ? 1 : 0.4,
                child: Row(
                  children: [
                    const SizedBox(width: 34),
                    Text('크기', style: gameText(13, color: Palette.textSoft, weight: FontWeight.w900)),
                    Expanded(
                      child: SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          activeTrackColor: Palette.mintShadow,
                          inactiveTrackColor: Palette.panelBorder,
                          thumbColor: Palette.yellow,
                          overlayColor: Palette.yellow.withValues(alpha: 0.25),
                          trackHeight: 6,
                        ),
                        child: Slider(
                          key: const ValueKey('settings-volume'),
                          value: game.soundVolume,
                          onChanged: on ? (v) => game.setSoundVolume(v) : null,
                          onChangeEnd: on
                              ? (v) {
                                  game.setSoundVolume(v, save: true);
                                  Sound.play(Sfx.meow);
                                }
                              : null,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 40,
                      child: Text('${(game.soundVolume * 100).round()}%',
                          textAlign: TextAlign.right,
                          style: gameText(13, weight: FontWeight.w900)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              _Row(
                icon: Icons.vibration_rounded,
                label: '진동',
                child: _Toggle(
                  key: const ValueKey('settings-vibration'),
                  on: game.vibrationOn,
                  onChanged: (v) {
                    game.setVibrationOn(v);
                    Sound.click();
                    Sound.light();
                  },
                ),
              ),
              const SizedBox(height: 16),
              Text('고양이 이삿짐센터 · 버전 $version',
                  textAlign: TextAlign.center, style: gameText(11.5, color: Palette.textSoft)),
            ],
          ),
        );
      },
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.child});
  final IconData icon;
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Palette.yellow.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: Palette.text, size: 22),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: gameText(15, weight: FontWeight.w900))),
          child,
        ],
      ),
    );
  }
}

/// A chunky on/off switch that says 켜짐 or 꺼짐.
class _Toggle extends StatelessWidget {
  const _Toggle({super.key, required this.on, required this.onChanged});
  final bool on;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onChanged(!on),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        width: 78,
        height: 34,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: on ? Palette.mint : Palette.panelBorder,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: Palette.outline, width: 2.5),
        ),
        child: Stack(
          children: [
            Align(
              alignment: on ? Alignment.centerLeft : Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Text(on ? '켜짐' : '꺼짐', style: gameText(12, weight: FontWeight.w900)),
              ),
            ),
            AnimatedAlign(
              duration: const Duration(milliseconds: 150),
              alignment: on ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: Colors.white,
                  shape: BoxShape.circle,
                  border: Border.all(color: Palette.outline, width: 2),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
