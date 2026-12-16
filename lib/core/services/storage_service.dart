import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../models/save_data.dart';

/// Keeps the save game in a JSON file in the app's private folder.
///
/// The folder comes from the Android side (`MainActivity`). When that is not
/// available (widget tests, other platforms) the game is kept in memory only.
class StorageService {
  StorageService({MethodChannel? channel})
      : _channel = channel ?? const MethodChannel('cat_moving_center/storage');

  /// A storage that never touches the disk.
  StorageService.memory() : _channel = null;

  final MethodChannel? _channel;
  File? _file;
  bool _resolved = false;
  String? _memory;

  static const fileName = 'save_game.json';

  Future<File?> _resolve() async {
    if (_resolved) return _file;
    _resolved = true;
    final channel = _channel;
    if (channel == null) return null;
    try {
      final dir = await channel.invokeMethod<String>('filesDir');
      if (dir != null && dir.isNotEmpty) _file = File('$dir/$fileName');
    } on MissingPluginException {
      _file = null;
    } on PlatformException {
      _file = null;
    }
    return _file;
  }

  /// Set when a save file exists but could not be read and could not be
  /// moved aside: then nothing is written, so the old file is never lost.
  bool _readOnly = false;

  /// Saves run one after another, so two never write the side file at once.
  Future<void> _queue = Future.value();

  /// The saved game, or null if there is none.
  ///
  /// A file that exists but can't be read is renamed to
  /// `save_game.broken-<time>.json` before a new game starts, so the old
  /// progress is kept on the phone.
  Future<SaveData?> load() async {
    final file = await _resolve();
    if (file == null) return _decode(_memory);
    try {
      if (!await file.exists()) return null;
    } catch (_) {
      _readOnly = true;
      return null;
    }
    try {
      final data = _decode(await file.readAsString());
      if (data != null) return data;
    } catch (_) {
      // Falls through to moving the file aside.
    }
    try {
      final stamp = DateTime.now().millisecondsSinceEpoch;
      await file.rename(file.path.replaceFirst('.json', '.broken-$stamp.json'));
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
    final file = await _resolve();
    if (file == null) {
      _memory = text;
      return;
    }
    if (_readOnly) return;
    // Write to a side file first so a crash never leaves half a save.
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename(file.path);
  }
}
