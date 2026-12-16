import 'package:material_ui/material_ui.dart';

import '../cats/pages/cats_page.dart';
import '../core/models/stage_data.dart';
import '../home/pages/home_page.dart';
import '../main/pages/main_page.dart';
import '../puzzle/pages/puzzle_page.dart';
import '../stage/pages/stage_page.dart';

/// Names of every page in the game.
class AppRoutes {
  AppRoutes._();

  /// Title screen ("메인 페이지").
  static const main = '/';

  /// The cats' house.
  static const home = '/home';

  /// Pick a moving job (stage).
  static const stages = '/stages';

  /// The 3-match game itself. Argument: the [StageDef].
  static const puzzle = '/puzzle';

  /// Owned cats: who lives in the house and who waits in storage.
  static const cats = '/cats';
}

/// The page system: every screen change goes through here, so they all
/// share one look (a soft fade with a little rise).
class AppPages {
  AppPages._();

  static Route<dynamic>? onGenerateRoute(RouteSettings settings) {
    final Widget page;
    switch (settings.name) {
      case AppRoutes.main:
        page = const MainPage();
      case AppRoutes.home:
        page = const HomePage();
      case AppRoutes.stages:
        page = const StagePage();
      case AppRoutes.puzzle:
        final stage = settings.arguments as StageDef? ?? StageDef.all.first;
        page = PuzzlePage(stage: stage);
      case AppRoutes.cats:
        page = const CatsPage();
      default:
        return null;
    }
    return _route(settings, page);
  }

  static Route<T> _route<T>(RouteSettings settings, Widget page) {
    return PageRouteBuilder<T>(
      settings: settings,
      transitionDuration: const Duration(milliseconds: 320),
      reverseTransitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (_, a, b) => page,
      transitionsBuilder: (_, a, b, child) {
        final curve = CurvedAnimation(parent: a, curve: Curves.easeOutCubic);
        return FadeTransition(
          opacity: curve,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.04), end: Offset.zero)
                .animate(curve),
            child: child,
          ),
        );
      },
    );
  }
}

/// Moving between pages.
class AppNav {
  AppNav._();

  /// Title -> house (the title page is left behind).
  static void toHome(BuildContext context) =>
      Navigator.of(context).pushReplacementNamed(AppRoutes.home);

  /// House -> stage list.
  static void toStages(BuildContext context) =>
      Navigator.of(context).pushNamed(AppRoutes.stages);

  /// Stage list -> the 3-match game.
  static void toPuzzle(BuildContext context, StageDef stage) =>
      Navigator.of(context).pushNamed(AppRoutes.puzzle, arguments: stage);

  /// Play the same stage again.
  static void retry(BuildContext context, StageDef stage) =>
      Navigator.of(context).pushReplacementNamed(AppRoutes.puzzle, arguments: stage);

  /// House -> cat list.
  static void toCats(BuildContext context) =>
      Navigator.of(context).pushNamed(AppRoutes.cats);

  /// Back to the house from anywhere.
  static void backToHome(BuildContext context) =>
      Navigator.of(context).popUntil(ModalRoute.withName(AppRoutes.home));

  /// Back to the stage list from the game.
  static void backToStages(BuildContext context) =>
      Navigator.of(context).popUntil(ModalRoute.withName(AppRoutes.stages));

  static void back(BuildContext context) => Navigator.of(context).maybePop();
}
