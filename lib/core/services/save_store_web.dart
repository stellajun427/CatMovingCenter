import 'dart:js_interop';

import 'package:flutter/services.dart';

@JS('localStorage')
external _Storage? get _localStorage;

extension type _Storage._(JSObject _) implements JSObject {
  external String? getItem(String key);
  external void setItem(String key, String value);
  external void removeItem(String key);
}

/// Keeps the save in the browser's local storage, so it stays when the page
/// is closed and opened again in the same browser at the same address.
class SaveStore {
  // The channel is only used on Android; the web keeps the same constructor.
  SaveStore(MethodChannel channel);

  static const key = 'cat_moving_center.save_game';

  _Storage? get _store {
    try {
      return _localStorage;
    } catch (_) {
      return null; // Storage turned off in the browser.
    }
  }

  Future<bool> available() async => _store != null;

  Future<String?> read() async => _store!.getItem(key);

  Future<void> write(String text) async => _store!.setItem(key, text);

  /// Keeps a save that could not be read under another key.
  Future<void> moveAside() async {
    final store = _store!;
    final old = store.getItem(key);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    if (old != null) store.setItem('$key.broken-$stamp', old);
    store.removeItem(key);
  }
}
