import 'package:flutter_test/flutter_test.dart';

import 'package:cat_moving_center/core/controllers/game_controller.dart';
import 'package:cat_moving_center/core/models/economy.dart';
import 'package:cat_moving_center/core/services/storage_service.dart';

void main() {
  test('offline gold stops at 8 hours and is kept for the card', () async {
    var now = DateTime(2026, 12, 28, 9);
    final game = GameController(runTimers: false, storage: StorageService.memory(), clock: () => now);
    await game.initialize();
    expect(Economy.offlineCapHours, 8);
    expect(game.offlineReport, isNull);

    // Away 2 hours: paid in full, not capped.
    final before = game.gold;
    now = now.add(const Duration(hours: 2));
    game.resumed();
    final two = game.offlineReport!;
    expect(two.gold, greaterThan(0));
    expect(game.gold - before, two.gold);
    expect(two.seconds, closeTo(2 * 3600, 1));
    expect(two.capped, isFalse);
    game.offlineGoldShown();
    expect(game.offlineReport, isNull);

    // Away 8 hours, then away 20 hours: the same pay, and the card says capped.
    now = now.add(const Duration(hours: 8));
    game.resumed();
    final eight = game.offlineReport!;
    expect(eight.capped, isFalse);
    game.offlineGoldShown();
    now = now.add(const Duration(hours: 20));
    game.resumed();
    final twenty = game.offlineReport!;
    expect(twenty.capped, isTrue);
    expect(twenty.seconds, closeTo(8 * 3600, 1));
    expect(twenty.gold, closeTo(eight.gold, eight.gold * 0.02 + 2));
  });
}
