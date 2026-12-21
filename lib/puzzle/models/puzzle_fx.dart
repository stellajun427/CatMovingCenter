import '../../core/models/catalog.dart';
import 'board.dart';

/// What the 3-match game is doing right now.
enum PuzzlePhase {
  /// Countdown before the clock starts.
  ready,

  /// Waiting for the player.
  idle,

  /// Two blocks are trading places.
  swap,

  /// The swap made no match, so the blocks go back.
  swapBack,

  /// Matches, falls and furniture pick-ups are playing out.
  settle,

  /// Cleared or failed.
  ended,
}

enum PuzzleResult { none, cleared, failed }

/// A block popping (short animation where it was).
class PopFx {
  PopFx(this.color, this.special, this.row, this.col, {this.crushed = false});

  /// [color] of a box breaking (drawn as wood).
  static const box = -1;

  final int color;
  final Special special;
  final int row;
  final int col;

  /// Pushed out by sinking furniture, not matched.
  final bool crushed;
  double t = 0;
}

/// A line or bomb block going off.
class BlastFx {
  BlastFx(this.special, this.row, this.col);
  final Special special;
  final int row;
  final int col;
  double t = 0;
}

/// Furniture lifted off the board at the guide line.
class CollectFx {
  CollectFx(this.kind, this.row, this.col, this.w, this.h, {this.junk});
  final FurnitureKind kind;
  final Junk? junk;
  final int row;
  final int col;
  final int w;
  final int h;
  double t = 0;
}

/// Short text that floats up over the board ("가구 등장!", "3 콤보").
class FloatText {
  FloatText(this.text, this.row, this.col);
  final String text;
  final double row;
  final double col;
  double t = 0;
}
