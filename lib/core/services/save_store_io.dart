import 'dart:io';

import 'package:flutter/services.dart';

/// Keeps the save in a JSON file in the app's private folder. The folder
/// comes from the Android side (`MainActivity`).
class SaveStore {
  SaveStore(this._channel);

  final MethodChannel _channel;
  File? _file;
  bool _resolved = false;

  /// False when there is no place to keep a save (widget tests, platforms
  /// without the Android channel): the game then lives in memory only.
  Future<bool> available() async => await _resolve() != null;

  Future<File?> _resolve() async {
    if (_resolved) return _file;
    _resolved = true;
    try {
      final dir = await _channel.invokeMethod<String>('filesDir');
      if (dir != null && dir.isNotEmpty) _file = File('$dir/$fileName');
    } on MissingPluginException {
      _file = null;
    } on PlatformException {
      _file = null;
    }
    return _file;
  }

  static const fileName = 'save_game.json';

  /// The saved text, or null when there is none. Throws when a save exists
  /// but can't be read.
  Future<String?> read() async {
    final file = (await _resolve())!;
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  /// Writes to a side file first so a crash never leaves half a save.
  Future<void> write(String text) async {
    final file = (await _resolve())!;
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(text, flush: true);
    await tmp.rename(file.path);
  }

  /// Keeps a save that could not be read as `save_game.broken-<time>.json`.
  Future<void> moveAside() async {
    final file = (await _resolve())!;
    final stamp = DateTime.now().millisecondsSinceEpoch;
    await file.rename(file.path.replaceFirst('.json', '.broken-$stamp.json'));
  }
}
