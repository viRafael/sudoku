import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/game_rules.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/services/clock.dart';
import 'package:sudoku/presentation/controllers/daily_providers.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/controllers/settings_controller.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/routes.dart';

/// De onde a partida foi aberta: para onde ela vai ao sair e ao concluir.
@immutable
class GamePlace {
  const new({
    required this.exit,
    required this.done,
    this.puzzle,
    this.duelId,
    this.rules = GameRules.normal,
    this.startsRunning = true,
  });

  new daily(DailyPuzzle this.puzzle)
    : exit = Routes.daily,
      done = Routes.dailyDone(puzzle),
      duelId = null,
      rules = GameRules.normal,
      startsRunning = true;

  new duel(String this.duelId)
    : exit = Routes.home,
      done = Routes.duelPage(duelId),
      puzzle = null,
      rules = GameRules.duel,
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

  /// Identificador do duelo, ou `null` fora dele.
  final String? duelId;
  final GameRules rules;

  /// O tempo corre assim que a partida abre. A normal é lida junto com o app e
  /// espera o "Continuar".
  final bool startsRunning;
}

final gamePlaceProvider = Provider<GamePlace>((ref) => GamePlace.normal);

/// As configurações como valem nesta partida. O duelo liga o aviso de erro
/// aqui, sem mexer no que a pessoa escolheu.
final gameSettingsProvider = Provider<Settings>(_gameSettings);

Settings _gameSettings(Ref ref) {
  final settings = ref.watch(settingsControllerProvider);
  return ref.watch(gamePlaceProvider).rules.alwaysShowMistakes
      ? settings.copyWith(highlightErrors: true)
      : settings;
}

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
/// resto (configurações, estatísticas) continua o do app. Com [clock], o tempo
/// também é outro.
List<Override> isolatedGame({
  required GamePlace place,
  required GameRepository games,
  required GameSession session,
  Clock? clock,
}) => [
  gamePlaceProvider.overrideWithValue(place),
  gameRepositoryProvider.overrideWithValue(games),
  initialGameProvider.overrideWithValue(session),
  gameSettingsProvider.overrideWith(_gameSettings),
  gameControllerProvider.overrideWith(GameController.new),
  if (clock != null) clockProvider.overrideWithValue(clock),
];

/// Abre [session] como partida separada para as telas em [child], já correndo.
/// Ao sair da árvore, o controlador grava o que faltar e é descartado.
class GameScope extends StatefulWidget {
  const new({
    required this.place,
    required this.games,
    required this.session,
    required this.child,
    this.clock,
    super.key,
  });

  final GamePlace place;
  final GameRepository games;
  final GameSession session;
  final Clock? clock;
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
      clock: widget.clock,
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
