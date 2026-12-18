import 'package:flutter/foundation.dart';

import '../../core/controllers/game_controller.dart';
import '../../core/models/economy.dart';
import '../../core/models/save_data.dart';

/// The cat list: who lives in the house, who waits in storage, and moving
/// cats between the two.
class CatsController extends ChangeNotifier {
  CatsController(this.game);

  final GameController game;

  /// A stored cat waiting to swap places with a house cat.
  int? _swapId;
  OwnedCat? get swapping => _swapId == null ? null : game.catById(_swapId!);

  List<OwnedCat> get houseCats => game.houseCats;
  List<OwnedCat> get storedCats => game.storedCats;
  bool get houseFull => houseCats.length >= Economy.maxCatsInHouse;

  /// Chance of each star rating (index 1 to 5) for tomorrow's visitor.
  List<double> get starOdds => game.starOdds;

  double perMinute(OwnedCat cat) => game.catPerMinute(cat);

  void toStorage(OwnedCat cat) {
    _swapId = null;
    game.putInStorage(cat.id);
    notifyListeners();
  }

  /// Brings a stored cat home. When the house is full, the next tap on a
  /// house cat picks who goes to storage instead.
  void toHouse(OwnedCat cat) {
    if (!houseFull) {
      _swapId = null;
      game.putInHouse(cat.id);
    } else {
      _swapId = _swapId == cat.id ? null : cat.id;
    }
    notifyListeners();
  }

  /// Second half of a swap: [houseCat] goes to storage.
  void swapWith(OwnedCat houseCat) {
    final id = _swapId;
    if (id == null) return;
    _swapId = null;
    game.swapCats(id, houseCat.id);
    notifyListeners();
  }

  // ------------------------------------------------------------ adoption

  int? _adoptId;
  OwnedCat? get adopting => _adoptId == null ? null : game.catById(_adoptId!);

  /// The last cat can't be sent away.
  bool get canAdopt => game.cats.length > 1;

  String? _note;
  String? get note => _note;

  void askAdopt(OwnedCat cat) {
    if (!canAdopt) return;
    _swapId = null;
    _adoptId = cat.id;
    notifyListeners();
  }

  void cancelAdopt() {
    _adoptId = null;
    notifyListeners();
  }

  void confirmAdopt() {
    final cat = adopting;
    _adoptId = null;
    if (cat != null) {
      final gold = game.adopt(cat.id);
      if (gold != null) _note = '${cat.name} 입양 완료 · 골드 +$gold';
    }
    notifyListeners();
  }

  bool cancelSwap() {
    if (_adoptId != null) {
      _adoptId = null;
      notifyListeners();
      return true;
    }
    if (_swapId == null) return false;
    _swapId = null;
    notifyListeners();
    return true;
  }
}
