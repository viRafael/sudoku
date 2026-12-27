import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/presentation/controllers/daily_providers.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/routes.dart';

/// De onde a partida foi aberta: para onde ela vai ao sair e ao concluir.
@immutable
class GamePlace {
  const new({
    required this.exit,
    required this.done,
    this.puzzle,
    this.startsRunning = true,
  });

  new daily(DailyPuzzle this.puzzle)
    : exit = Routes.daily,
      done = Routes.dailyDone(puzzle),
      startsRunning = true;

  /// A partida normal, aberta pela tela inicial.
  static const normal = GamePlace(
    exit: Routes.home,
    done: Routes.done,
    startsRunning: false,
  );

  /// Caminho da tela a que "voltar" leva.
  final String exit;

  /// Caminho da tela de conclusão.
  final String done;

  /// O tabuleiro do desafio diário, ou `null` fora dele.
  final DailyPuzzle? puzzle;

  /// O tempo corre assim que a partida abre. A normal é lida junto com o app e
  /// espera o "Continuar".
  final bool startsRunning;
}

final gamePlaceProvider = Provider<GamePlace>((ref) => GamePlace.normal);

/// Vai da partida, ou da conclusão dela, para [path]. No desafio diário, o
/// calendário volta com o que acabou de mudar.
void goFromGame(BuildContext context, WidgetRef ref, String path) {
  if (ref.read(gamePlaceProvider).puzzle != null) {
    ref
      ..invalidate(dailyProgressProvider)
      ..invalidate(dailySavedProvider);
  }
  context.go(path);
}

/// Uma partida separada da normal: controlador, estado e arquivo próprios. O
/// resto (configurações, relógio, estatísticas) continua o do app.
List<Override> isolatedGame({
  required GamePlace place,
  required GameRepository games,
  required GameSession session,
}) => [
  gamePlaceProvider.overrideWithValue(place),
  gameRepositoryProvider.overrideWithValue(games),
  initialGameProvider.overrideWithValue(session),
  gameControllerProvider.overrideWith(GameController.new),
];

/// Abre [session] como partida separada para as telas em [child], já correndo.
/// Ao sair da árvore, o controlador grava o que faltar e é descartado.
class GameScope extends StatefulWidget {
  const new({
    required this.place,
    required this.games,
    required this.session,
    required this.child,
    super.key,
  });

  final GamePlace place;
  final GameRepository games;
  final GameSession session;
  final Widget child;

  @override
  State<GameScope> createState() => _GameScopeState();
}

class _GameScopeState extends State<GameScope> {
  late final ProviderContainer _container = ProviderContainer(
    parent: ProviderScope.containerOf(context, listen: false),
    overrides: isolatedGame(
      place: widget.place,
      games: widget.games,
      session: widget.session,
    ),
  );

  @override
  void dispose() {
    _container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      UncontrolledProviderScope(container: _container, child: widget.child);
}
