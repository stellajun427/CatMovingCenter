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

  /// The saved game, or null if there is none (or it can't be read).
  Future<SaveData?> load() async {
    try {
      final file = await _resolve();
      final text = file == null
          ? _memory
          : (await file.exists() ? await file.readAsString() : null);
      if (text == null || text.isEmpty) return null;
      final json = jsonDecode(text);
      if (json is! Map) return null;
      return SaveData.fromJson(json.cast<String, Object?>());
    } catch (_) {
      return null;
    }
  }

  Future<void> save(SaveData data) async {
    final text = jsonEncode(data.toJson());
    final file = await _resolve();
    if (file == null) {
      _memory = text;
      return;
    }
    // Write to a side file first so a crash never leaves half a save.
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename(file.path);
  }
}
