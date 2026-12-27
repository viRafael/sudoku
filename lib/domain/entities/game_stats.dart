import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';

/// Totais das partidas concluídas num nível.
///
/// Uma partida com dica conta em [completed], mas fica fora dos tempos: com
/// dicas sem limite, ela bateria qualquer recorde.
@immutable
final class LevelStats {
  const new({
    this.completed = 0,
    this.timed = 0,
    this.total = Duration.zero,
    this.best,
  });

  static const empty = LevelStats();

  /// Partidas concluídas, com ou sem dica.
  final int completed;

  /// Partidas concluídas sem dica: as que entram nos tempos.
  final int timed;

  /// Soma dos tempos das partidas em [timed].
  final Duration total;

  /// Menor tempo sem dica, ou `null` se não houver nenhum.
  final Duration? best;

  /// Tempo médio sem dica, ou `null` se não houver nenhum.
  Duration? get average => timed == 0
      ? null
      : Duration(milliseconds: (total.inMilliseconds / timed).round());

  LevelStats add(Duration elapsed, {required bool withHints}) {
    if (withHints) {
      return LevelStats(
        completed: completed + 1,
        timed: timed,
        total: total,
        best: best,
      );
    }
    return LevelStats(
      completed: completed + 1,
      timed: timed + 1,
      total: total + elapsed,
      best: switch (best) {
        final current? when current <= elapsed => current,
        _ => elapsed,
      },
    );
  }

  @override
  bool operator ==(Object other) =>
      other is LevelStats &&
      other.completed == completed &&
      other.timed == timed &&
      other.total == total &&
      other.best == best;

  @override
  int get hashCode => Object.hash(completed, timed, total, best);
}

/// Estatísticas do jogador: só totais, nenhum histórico de partidas.
@immutable
final class GameStats {
  new({
    Map<Difficulty, LevelStats> levels = const {},
    List<String> recent = const [],
    this.restarted = false,
  }) : _levels = Map.unmodifiable(levels),
       recent = List.unmodifiable(recent);

  /// Quantas partidas ficam em [recent].
  static const int recentLimit = 8;

  final Map<Difficulty, LevelStats> _levels;

  /// Pistas das últimas partidas contadas, a mais nova no fim.
  ///
  /// A partida é contada antes de o salvamento ser apagado. Se o app morrer
  /// nesse intervalo, ela volta como "em andamento", e concluí-la de novo não
  /// pode contar outra vez.
  final List<String> recent;

  /// A contagem recomeçou porque o arquivo anterior estava ilegível, e a
  /// pessoa ainda não foi avisada.
  final bool restarted;

  LevelStats operator [](Difficulty d) => _levels[d] ?? LevelStats.empty;

  bool get isEmpty => Difficulty.values.every((d) => this[d].completed == 0);

  /// Conta a partida concluída [session]. Devolve a própria instância se ela
  /// já foi contada.
  GameStats record(GameSession session) {
    final puzzle = _puzzleOf(session);
    if (recent.contains(puzzle)) return this;
    final d = session.difficulty;
    final kept = [...recent, puzzle];
    return GameStats(
      levels: {
        ..._levels,
        d: this[d].add(session.elapsed, withHints: session.hintsUsed > 0),
      },
      recent: kept.sublist(
        kept.length > recentLimit ? kept.length - recentLimit : 0,
      ),
      restarted: restarted,
    );
  }

  /// A pessoa já viu o aviso de [restarted].
  GameStats acknowledged() =>
      restarted ? GameStats(levels: _levels, recent: recent) : this;

  /// As pistas do tabuleiro, em 81 dígitos (0 = vazia).
  static String _puzzleOf(GameSession s) => [
    for (final c in s.board.cells)
      if (c.isGiven) c.value else 0,
  ].join();

  @override
  bool operator ==(Object other) =>
      other is GameStats &&
      other.restarted == restarted &&
      Difficulty.values.every((d) => other[d] == this[d]) &&
      other.recent.join(',') == recent.join(',');

  @override
  int get hashCode => Object.hash(
    restarted,
    Object.hashAll([for (final d in Difficulty.values) this[d]]),
    Object.hashAll(recent),
  );
}
