import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/screens/completion_screen.dart';
import 'package:sudoku/presentation/screens/daily_game_scope.dart';
import 'package:sudoku/presentation/screens/daily_screen.dart';
import 'package:sudoku/presentation/screens/duel_game_scope.dart';
import 'package:sudoku/presentation/screens/duel_page.dart';
import 'package:sudoku/presentation/screens/duel_screen.dart';
import 'package:sudoku/presentation/screens/game_screen.dart';
import 'package:sudoku/presentation/screens/home_screen.dart';
import 'package:sudoku/presentation/screens/mode_game_scope.dart';
import 'package:sudoku/presentation/screens/modes_screen.dart';
import 'package:sudoku/presentation/screens/settings_screen.dart';
import 'package:sudoku/presentation/screens/stats_screen.dart';
import 'package:sudoku/presentation/screens/training_screen.dart';
import 'package:sudoku/presentation/screens/variant_screen.dart';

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
        GoRoute(
          path: Routes.duels.substring(1),
          builder: (context, state) => const DuelScreen(),
          routes: [
            GoRoute(
              path: ':id',
              builder: (context, state) =>
                  DuelPage(id: state.pathParameters['id']!),
              routes: [
                GoRoute(
                  path: 'play',
                  builder: (context, state) {
                    final id = state.pathParameters['id']!;
                    return DuelGameScope(
                      key: ValueKey(id),
                      id: id,
                      child: const GameScreen(),
                    );
                  },
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: Routes.modes.substring(1),
          builder: (context, state) => const ModesScreen(),
          routes: [
            GoRoute(
              path: ':mode',
              redirect: (context, state) =>
                  Routes.mode(state.pathParameters) == null
                  ? Routes.modes
                  : null,
              builder: (context, state) => switch (Routes.mode(
                state.pathParameters,
              )!) {
                GameMode.training => const TrainingScreen(),
                final mode => VariantScreen(key: ValueKey(mode), mode: mode),
              },
              routes: [
                GoRoute(
                  path: 'learn/:technique',
                  redirect: (context, state) =>
                      _technique(state) == null ? Routes.modes : null,
                  builder: (context, state) =>
                      TechniqueScreen(technique: _technique(state)!),
                ),
                // Jogo e conclusão dividem a mesma partida, separada das
                // outras.
                ShellRoute(
                  builder: (context, state, child) => ModeGameScope(
                    mode: Routes.mode(state.pathParameters)!,
                    child: child,
                  ),
                  routes: [
                    GoRoute(
                      path: 'play',
                      builder: (context, state) => const GameScreen(),
                    ),
                    GoRoute(
                      path: 'done',
                      builder: (context, state) => const CompletionScreen(),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        GoRoute(
          path: Routes.daily.substring(1),
          builder: (context, state) => const DailyScreen(),
          routes: [
            // Jogo e conclusão dividem a mesma partida, separada da normal.
            ShellRoute(
              builder: (context, state, child) {
                final puzzle = Routes.dailyPuzzle(state.pathParameters)!;
                return DailyGameScope(
                  key: ValueKey(puzzle),
                  puzzle: puzzle,
                  child: child,
                );
              },
              routes: [
                GoRoute(
                  path: ':date/:level',
                  redirect: _onlyDailyPuzzles,
                  builder: (context, state) => const GameScreen(),
                ),
                GoRoute(
                  path: ':date/:level/done',
                  redirect: _onlyDailyPuzzles,
                  builder: (context, state) => const CompletionScreen(),
                ),
              ],
            ),
          ],
        ),
      ],
    ),
  ],
);

HintTechnique? _technique(GoRouterState state) =>
    HintTechnique.trainable.asNameMap()[state.pathParameters['technique']];

String? _onlyDailyPuzzles(BuildContext context, GoRouterState state) =>
    Routes.dailyPuzzle(state.pathParameters) == null ? Routes.daily : null;
