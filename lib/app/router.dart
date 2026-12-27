import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/screens/completion_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/screens/settings_screen.dart';
import 'package:sudoku/presentation/screens/stats_screen.dart';

final routerProvider = Provider<GoRouter>((ref) {
  final router = createRouter();
  ref.onDispose(router.dispose);
  return router;
});

/// Rotas declarativas (go_router). Todas as outras telas ficam sobre a tela
/// inicial, então "voltar" sempre leva ao início.
GoRouter createRouter({Widget home = const HomeScreen()}) => GoRouter(
  routes: [
    GoRoute(
      path: Routes.home,
      builder: (context, state) => home,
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
        GoRoute(
          path: Routes.stats.substring(1),
          builder: (context, state) => const StatsScreen(),
        ),
      ],
    ),
  ],
);
