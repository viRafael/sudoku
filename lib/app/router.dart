import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/screens/completion_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/screens/settings_screen.dart';

/// Rotas declarativas (go_router). Jogo, conclusão e configurações ficam
/// sobre a tela inicial, então "voltar" sempre leva ao início.
final routerProvider = Provider<GoRouter>((ref) {
  final router = GoRouter(
    routes: [
      GoRoute(
        path: Routes.home,
        builder: (context, state) => const HomeScreen(),
        routes: [
          GoRoute(
            path: Routes.game.substring(1),
            builder: (context, state) => const GameScreen(),
          ),
          GoRoute(
            path: Routes.done.substring(1),
            builder: (context, state) => const CompletionScreen(),
          ),
          GoRoute(
            path: Routes.settings.substring(1),
            builder: (context, state) => const SettingsScreen(),
          ),
        ],
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});
