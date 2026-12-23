import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Short sound effects. The sounds live in the Android app; elsewhere (web,
/// tests) playing does nothing.
enum Sfx { click, pop, coin, win, fail, load, meow }

/// Plays sound effects and the little buzzes, following the player's
/// settings. Settings are kept in the save; [GameController] copies them in.
class Sound {
  Sound._();

  static const _channel = MethodChannel('cat_moving_center/sound');
  static final _rng = math.Random();

  /// 효과음 on or off.
  static bool on = true;

  /// 효과음 크기, 0 to 1.
  static double volume = 0.8;

  /// 진동 on or off.
  static bool vibrate = true;

  static final _last = <Sfx, int>{};

  /// Plays [s] once. The same sound is not repeated within a few frames,
  /// so a big cascade doesn't turn into noise.
  static void play(Sfx s) {
    if (!on || volume <= 0) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (now - (_last[s] ?? 0) < 60) return;
    _last[s] = now;
    final name = s == Sfx.meow ? 'meow${_rng.nextInt(3) + 1}' : s.name;
    // A little pitch change keeps repeated pops from sounding the same.
    final rate = s == Sfx.pop || s == Sfx.meow ? 0.92 + _rng.nextDouble() * 0.16 : 1.0;
    try {
      _channel
          .invokeMethod<void>('play', {'name': name, 'volume': volume, 'rate': rate})
          .catchError((Object _) {});
    } catch (_) {
      // No sound player here (web or tests).
    }
  }

  static void click() => play(Sfx.click);

  static void selection() {
    if (vibrate) HapticFeedback.selectionClick();
  }

  static void light() {
    if (vibrate) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (vibrate) HapticFeedback.mediumImpact();
  }
}

/// Wraps a button's tap so it plays the click first.
VoidCallback? withClick(VoidCallback? f) => f == null
    ? null
    : () {
        Sound.click();
        f();
      };
