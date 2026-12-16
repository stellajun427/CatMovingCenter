import 'package:flutter/foundation.dart';

import '../../core/controllers/game_controller.dart';
import '../../core/models/stage_data.dart';

/// The stage list: which jobs are open and which one is being looked at.
class StageController extends ChangeNotifier {
  StageController(this.game);

  final GameController game;

  List<StageDef> get stages => StageDef.all;

  StageDef? _selected;
  StageDef? get selected => _selected;

  bool isUnlocked(StageDef stage) => game.isUnlocked(stage);
  bool isCleared(StageDef stage) => stage.number <= game.clearedStage;

  /// Opens the job card. Locked jobs only say how to unlock them.
  bool select(StageDef stage) {
    if (!isUnlocked(stage)) return false;
    _selected = stage;
    notifyListeners();
    return true;
  }

  void close() {
    if (_selected == null) return;
    _selected = null;
    notifyListeners();
  }
}
