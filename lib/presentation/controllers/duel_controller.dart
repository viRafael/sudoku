import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/usecases/duel_actions.dart';
import 'package:sudoku/presentation/di.dart';

final duelActionsProvider = Provider<DuelActions>(
  (ref) => DuelActions(
    duels: ref.watch(duelRepositoryProvider),
    stats: ref.watch(statsRepositoryProvider),
    generator: ref.watch(puzzleGeneratorProvider),
    checker: ref.watch(puzzleCheckerProvider),
    clock: ref.watch(bootClockProvider),
  ),
);

final duelControllerProvider =
    AsyncNotifierProvider<DuelController, Result<DuelBook>>(DuelController.new);

/// Os duelos como estão guardados. Toda mudança passa por aqui e relê o
/// arquivo, para as telas nunca mostrarem outra coisa.
///
/// Só é lido depois do primeiro quadro: não atrasa a abertura do app.
class DuelController extends AsyncNotifier<Result<DuelBook>> {
  DuelActions get _actions => ref.read(duelActionsProvider);

  @override
  Future<Result<DuelBook>> build() {
    // O prazo pode ter acabado com o app fora da tela.
    final lifecycle = AppLifecycleListener(onShow: refresh);
    ref.onDispose(lifecycle.dispose);
    return _actions.open();
  }

  Future<void> refresh() async {
    await future;
    final book = await _actions.open();
    if (ref.mounted) state = AsyncData(book);
  }

  Future<T> _then<T>(Future<T> action) async {
    final result = await action;
    await refresh();
    return result;
  }

  Future<Result<String>> create(Difficulty level) =>
      _then(_actions.create(level));

  Future<ReceivedCode> receive(String text) => _then(_actions.receive(text));

  Future<StartOutcome> start(String id) => _then(_actions.start(id));

  Future<Result<OpenedDuel?>> resume(String id) => _then(_actions.resume(id));

  Future<Duration?> elapsed(String id) => _actions.elapsed(id);

  Future<Result<void>> finish(String id, {required int mistakes}) =>
      _then(_actions.finish(id, mistakes: mistakes));

  Future<Result<void>> giveUp(String id, {required int mistakes}) =>
      _then(_actions.giveUp(id, mistakes: mistakes));

  Future<Result<String>> rematch(String id) => _then(_actions.rematch(id));

  Future<void> hide(String id) => _then(_actions.hide(id));

  Future<void> seen(String id) => _then(_actions.seen(id));

  /// Não relê: o aviso fica na tela até a pessoa sair dela.
  Future<void> acknowledgeRestart() => _actions.acknowledgeRestart();
}
