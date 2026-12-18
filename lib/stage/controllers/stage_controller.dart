import 'package:flutter/foundation.dart';

import '../../core/controllers/game_controller.dart';
import '../../core/models/economy.dart';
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

  /// Furniture stars still missing before [stage] opens.
  int missingStars(StageDef stage) =>
      isCleared(stage) ? 0 : game.missingStars(stage);
  int get starSum => game.starSum;
  bool previousCleared(StageDef stage) => stage.number <= game.clearedStage + 1;

  /// Opens the job card. Locked jobs only say how to unlock them.
  bool select(StageDef stage) {
    if (!isUnlocked(stage)) return false;
    _selected = stage;
    _note = null;
    notifyListeners();
    return true;
  }

  void close() {
    if (_selected == null && _note == null) return;
    _selected = null;
    _note = null;
    notifyListeners();
  }

  int starsNeeded(StageDef stage) => Economy.starsToUnlock(stage.number);

  /// [stage] with today's furniture list (it changes once a day).
  StageDef offer(StageDef stage) => game.offerFor(stage);

  /// Gold to draw a new list for [stage] right away.
  int refreshCost(StageDef stage) => stage.refreshCost;
  bool canRefresh(StageDef stage) => game.gold >= stage.refreshCost;

  String? _note;

  /// A short line under the list after a refresh try.
  String? get note => _note;

  /// Pays gold for a new furniture list for the open job.
  bool refresh() {
    final stage = _selected;
    if (stage == null) return false;
    final ok = game.buyOfferRefresh(stage);
    _note = ok ? '새 가구 목록을 받았어요' : '골드가 모자라요';
    notifyListeners();
    return ok;
  }
}
