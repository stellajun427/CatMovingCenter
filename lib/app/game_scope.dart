import 'package:material_ui/material_ui.dart';

import '../core/controllers/game_controller.dart';

/// Hands the shared [GameController] to every page below it.
class GameScope extends InheritedNotifier<GameController> {
  const GameScope({
    super.key,
    required GameController controller,
    required super.child,
  }) : super(notifier: controller);

  /// The game, and rebuild when it changes.
  static GameController of(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<GameScope>()!
      .notifier!;

  /// The game, without listening for changes (for button handlers).
  static GameController read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<GameScope>()!.notifier!;
}
