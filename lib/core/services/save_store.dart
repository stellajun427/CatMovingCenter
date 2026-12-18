// Where the save game lives: a file on Android and desktop, the browser's
// local storage on the web. The right one is picked at compile time.
export 'save_store_io.dart' if (dart.library.js_interop) 'save_store_web.dart';
