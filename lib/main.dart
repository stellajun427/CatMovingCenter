import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/palette.dart';
import 'screens/title_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    statusBarIconBrightness: Brightness.dark,
  ));
  runApp(const CatMovingApp());
}

class CatMovingApp extends StatelessWidget {
  const CatMovingApp({super.key, this.animate = true});

  /// Tests can turn off frame tickers so pumpAndSettle can finish.
  final bool animate;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '고양이 이삿짐센터',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Palette.yellow),
        scaffoldBackgroundColor: Palette.skyBottom,
      ),
      home: TitleScreen(animate: animate),
    );
  }
}
