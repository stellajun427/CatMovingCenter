import 'package:flutter_test/flutter_test.dart';

import 'package:cat_moving_center/core/models/stage_data.dart';
import 'package:cat_moving_center/puzzle/controllers/puzzle_controller.dart';

import 'puzzle_play_test.dart' show play;

/// Prints how often a simple bot clears each stage in the 60 second limit,
/// so the balance can be read from the CI log. It checks nothing else.
void main() {
  test('clear rate per stage at 60 seconds', () async {
    const seeds = 4;
    final line = StringBuffer('CLEARRATE');
    for (var i = 0; i < StageDef.all.length; i++) {
      var clears = 0;
      var got = 0;
      for (var seed = 0; seed < seeds; seed++) {
        final (c, _) = await play(i, seed);
        expect(c.phase, PuzzlePhase.ended, reason: 'stage ${i + 1}');
        if (c.result == PuzzleResult.cleared) clears++;
        got += c.collected.length;
      }
      line.write(' s${i + 1}=$clears/$seeds(${(got / seeds).toStringAsFixed(1)})');
    }
    // ignore: avoid_print
    print(line);
  }, timeout: const Timeout(Duration(minutes: 10)));
}
