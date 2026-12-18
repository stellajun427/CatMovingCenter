import 'dart:convert';

import 'package:flutter/services.dart';

import '../models/save_data.dart';
import 'save_store.dart';

/// Keeps the save game: a JSON file in the app's private folder on Android,
/// the browser's local storage on the web.
///
/// When neither is available (widget tests, other platforms) the game is
/// kept in memory only.
class StorageService {
  StorageService({MethodChannel? channel})
      : _store = SaveStore(
            channel ?? const MethodChannel('cat_moving_center/storage'));

  /// A storage that never touches the disk.
  StorageService.memory() : _store = null;

  final SaveStore? _store;
  bool? _available;
  String? _memory;

  Future<SaveStore?> _resolve() async {
    final store = _store;
    if (store == null) return null;
    _available ??= await store.available();
    return _available! ? store : null;
  }

  /// Set when a save exists but could not be read and could not be
  /// moved aside: then nothing is written, so the old save is never lost.
  bool _readOnly = false;

  /// Saves run one after another, so two never write at once.
  Future<void> _queue = Future.value();

  /// The saved game, or null if there is none.
  ///
  /// A save that exists but can't be read is kept aside (on Android as
  /// `save_game.broken-<time>.json`) before a new game starts, so the old
  /// progress is never thrown away.
  Future<SaveData?> load() async {
    final store = await _resolve();
    if (store == null) return _decode(_memory);
    String? text;
    try {
      text = await store.read();
    } catch (_) {
      // Can't read it: keep it aside, or if that fails write nothing over it.
      try {
        await store.moveAside();
      } catch (_) {
        _readOnly = true;
      }
      return null;
    }
    if (text == null) return null;
    try {
      final data = _decode(text);
      if (data != null) return data;
    } catch (_) {
      // Falls through to moving the save aside.
    }
    try {
      await store.moveAside();
    } catch (_) {
      _readOnly = true;
    }
    return null;
  }

  static SaveData? _decode(String? text) {
    if (text == null || text.isEmpty) return null;
    final json = jsonDecode(text);
    if (json is! Map) return null;
    return SaveData.fromJson(json.cast<String, Object?>());
  }

  /// Writes [data] as it is right now. Saves are queued in order.
  Future<void> save(SaveData data) {
    final text = jsonEncode(data.toJson());
    final next = _queue.then((_) => _write(text));
    _queue = next.catchError((Object _) {});
    return next;
  }

  Future<void> _write(String text) async {
    final store = await _resolve();
    if (store == null) {
      _memory = text;
      return;
    }
    if (_readOnly) return;
    await store.write(text);
  }
}
