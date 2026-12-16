import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/game_scope.dart';
import 'app/pages.dart';
import 'app/palette.dart';
import 'core/controllers/game_controller.dart';
import 'core/services/storage_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));
  runApp(const CatMovingApp());
}

class CatMovingApp extends StatefulWidget {
  const CatMovingApp({super.key, this.animate = true, this.game});

  /// Tests turn off frame tickers and timers so pumpAndSettle can finish.
  final bool animate;

  /// Tests can pass in a prepared game.
  final GameController? game;

  @override
  State<CatMovingApp> createState() => _CatMovingAppState();
}

class _CatMovingAppState extends State<CatMovingApp> with WidgetsBindingObserver {
  late final GameController _game = widget.game ??
      GameController(
        runTimers: widget.animate,
        storage: widget.animate ? StorageService() : StorageService.memory(),
      );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (!_game.ready) _game.initialize();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (widget.game == null) _game.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.detached:
        _game.paused();
      case AppLifecycleState.resumed:
        _game.resumed();
      case AppLifecycleState.inactive:
      case AppLifecycleState.hidden:
        // Passed through on the way out and on the way back; marking the
        // time here would wipe out the gold earned while away.
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return GameScope(
      controller: _game,
      child: MaterialApp(
        title: '고양이 이삿짐센터',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(seedColor: Palette.yellow),
          scaffoldBackgroundColor: Palette.skyBottom,
        ),
        initialRoute: AppRoutes.main,
        onGenerateRoute: AppPages.onGenerateRoute,
      ),
    );
  }
}
