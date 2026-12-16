import 'dart:math' as math;

import 'package:flutter/foundation.dart';

/// State of the title page: the clock for its little animations and whether
/// the player already tapped to start.
class MainController extends ChangeNotifier {
  double _time = 0;
  bool _leaving = false;

  double get time => _time;

  /// Blinking of the "tap to start" label, 0..1.
  double get blink => (1 + math.sin(_time * 4)) / 2;

  void tick(Duration elapsed) {
    _time = elapsed.inMicroseconds / 1e6;
    notifyListeners();
  }

  /// True only for the first tap, so the page is left once.
  bool requestStart() {
    if (_leaving) return false;
    _leaving = true;
    return true;
  }
}
