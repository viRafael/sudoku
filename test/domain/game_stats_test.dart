import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/game_stats.dart';

import '../support/fakes.dart';

/// Partida concluída e diferente das outras: cada [seed] deixa vazia uma
/// célula distinta, então as pistas mudam.
GameSession finished(
  int seed, {
  Difficulty difficulty = Difficulty.hard,
  Duration elapsed = const Duration(minutes: 10),
  int hints = 0,
}) => GameSession.start(
  difficulty: difficulty,
  givens: List.of(puzzleSolution)..[seed] = 0,
  solution: puzzleSolution,
).copyWith(elapsed: elapsed, hintsUsed: hints);

void main() {
  test('sem partidas: tudo vazio', () {
    final s = GameStats();
    expect(s.isEmpty, isTrue);
    for (final d in Difficulty.values) {
      expect(s[d].completed, 0);
      expect(s[d].best, isNull);
      expect(s[d].average, isNull);
    }
  });

  test('conta no nível certo, com melhor tempo e média', () {
    var s = GameStats();
    for (final (i, min) in [12, 8, 13].indexed) {
      s = s.record(finished(i, elapsed: Duration(minutes: min)));
    }
    expect(s[Difficulty.hard].completed, 3);
    expect(s[Difficulty.hard].best, const Duration(minutes: 8));
    expect(s[Difficulty.hard].average, const Duration(minutes: 11));
    expect(s[Difficulty.easy], LevelStats.empty);
    expect(s.isEmpty, isFalse);
  });

  test('partida com dica conta como concluída, mas fica fora dos tempos', () {
    final onlyHints = GameStats().record(
      finished(0, elapsed: const Duration(seconds: 9), hints: 1),
    );
    expect(onlyHints[Difficulty.hard].completed, 1);
    expect(onlyHints[Difficulty.hard].timed, 0);
    expect(onlyHints[Difficulty.hard].best, isNull);
    expect(onlyHints[Difficulty.hard].average, isNull);

    final both = onlyHints.record(finished(1));
    expect(both[Difficulty.hard].completed, 2);
    expect(both[Difficulty.hard].best, const Duration(minutes: 10));
    expect(both[Difficulty.hard].average, const Duration(minutes: 10));
  });

  test('a mesma partida não conta duas vezes, nem com outro tempo', () {
    final once = GameStats().record(finished(0));
    final again = once.record(finished(0, elapsed: const Duration(minutes: 1)));
    expect(identical(again, once), isTrue);
  });

  test('guarda só as últimas partidas contadas', () {
    var s = GameStats();
    for (var i = 0; i < 20; i++) {
      s = s.record(finished(i));
    }
    expect(s[Difficulty.hard].completed, 20);
    expect(s.recent, hasLength(GameStats.recentLimit));
    expect(identical(s.record(finished(19)), s), isTrue);
    expect(identical(s.record(finished(12)), s), isTrue);
  });

  test('o aviso de recomeço continua até a pessoa ver', () {
    final s = GameStats(restarted: true).record(finished(0));
    expect(s.restarted, isTrue);
    expect(s.acknowledged().restarted, isFalse);
    expect(s.acknowledged()[Difficulty.hard], s[Difficulty.hard]);
    expect(s.acknowledged().recent, s.recent);
  });
}
