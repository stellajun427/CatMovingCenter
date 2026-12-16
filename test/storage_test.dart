import 'dart:io';

import 'package:cat_moving_center/core/models/save_data.dart';
import 'package:cat_moving_center/core/services/storage_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('cat_moving_center/storage');
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('cat_save_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => dir.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    dir.deleteSync(recursive: true);
  });

  test('saves and loads a game', () async {
    final a = StorageService();
    final s = SaveData.fresh('2026-12-16')..gold = 321;
    await a.save(s);
    final back = await StorageService().load();
    expect(back?.gold, 321);
  });

  test('quick saves in a row all land, the last one wins', () async {
    final a = StorageService();
    final futures = [
      for (var g = 1; g <= 5; g++) a.save(SaveData.fresh('x')..gold = g),
    ];
    await Future.wait(futures);
    final back = await StorageService().load();
    expect(back?.gold, 5);
    expect(File('${dir.path}/save_game.json.tmp').existsSync(), isFalse);
  });

  test('an unreadable save is kept aside, not overwritten', () async {
    File('${dir.path}/save_game.json').writeAsStringSync('{"gold": "oops"');
    final a = StorageService();
    expect(await a.load(), isNull);
    final broken = dir
        .listSync()
        .whereType<File>()
        .where((f) => f.path.contains('broken'))
        .toList();
    expect(broken, hasLength(1));
    expect(broken.single.readAsStringSync(), '{"gold": "oops"');
    await a.save(SaveData.fresh('x')..gold = 7);
    expect((await StorageService().load())?.gold, 7);
  });
}
