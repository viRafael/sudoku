import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/routes.dart';

/// De onde a partida foi aberta: para onde ela vai ao sair e ao concluir.
@immutable
class GamePlace {
  const new({required this.exit, required this.done});

  /// A partida normal, aberta pela tela inicial.
  static const normal = GamePlace(exit: Routes.home, done: Routes.done);

  /// Caminho da tela a que "voltar" leva.
  final String exit;

  /// Caminho da tela de conclusão.
  final String done;
}

final gamePlaceProvider = Provider<GamePlace>((ref) => GamePlace.normal);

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
  void initState() {
    super.initState();
    // Aberta com o app fora da tela, a partida espera pausada.
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (lifecycle == null || lifecycle == AppLifecycleState.resumed) {
      _container.read(gameControllerProvider.notifier).resume();
    }
  }

  @override
  void dispose() {
    _container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      UncontrolledProviderScope(container: _container, child: widget.child);
}
