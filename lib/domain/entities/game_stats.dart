import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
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

/// Totais dos duelos.
@immutable
final class DuelStats {
  new({
    this.won = 0,
    this.lost = 0,
    Map<Difficulty, Duration> best = const {},
    List<String> recent = const [],
  }) : best = Map.unmodifiable(best),
       recent = List.unmodifiable(recent);

  final int won;
  final int lost;

  /// Melhor tempo de cada nível já terminado em duelo. Um tempo aproximado não
  /// entra.
  final Map<Difficulty, Duration> best;

  /// Últimos duelos somados em [won] ou [lost], pelo identificador. Se o app
  /// morrer entre somar e anotar no duelo, ele não conta duas vezes.
  final List<String> recent;

  bool get isEmpty => won == 0 && lost == 0 && best.isEmpty;

  DuelStats _record(Duel duel) {
    final mine = duel.mine;
    if (mine == null) return this;
    final d = duel.level;
    final counts = !mine.gaveUp && !mine.approximate;
    final current = best[d];
    final won = recent.contains(duel.id) ? null : duel.wonForStats;
    final kept = [...recent, if (won != null) duel.id];
    return DuelStats(
      won: this.won + (won ?? false ? 1 : 0),
      lost: lost + (won ?? true ? 0 : 1),
      best: {
        ...best,
        if (counts && (current == null || mine.time < current)) d: mine.time,
      },
      recent: kept.sublist(
        kept.length > GameStats.recentLimit
            ? kept.length - GameStats.recentLimit
            : 0,
      ),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DuelStats &&
      other.won == won &&
      other.lost == lost &&
      Difficulty.values.every((d) => other.best[d] == best[d]) &&
      other.recent.join(',') == recent.join(',');

  @override
  int get hashCode => Object.hash(
    won,
    lost,
    Object.hashAll([for (final d in Difficulty.values) best[d]]),
    Object.hashAll(recent),
  );
}

/// Estatísticas do jogador: só totais, nenhum histórico de partidas.
@immutable
final class GameStats {
  new({
    Map<Difficulty, LevelStats> levels = const {},
    List<String> recent = const [],
    DuelStats? duels,
    this.restarted = false,
  }) : _levels = Map.unmodifiable(levels),
       recent = List.unmodifiable(recent),
       duels = duels ?? DuelStats();

  /// Quantas partidas ficam em [recent].
  static const int recentLimit = 8;

  final Map<Difficulty, LevelStats> _levels;

  /// Pistas das últimas partidas contadas, a mais nova no fim.
  ///
  /// A partida é contada antes de o salvamento ser apagado. Se o app morrer
  /// nesse intervalo, ela volta como "em andamento", e concluí-la de novo não
  /// pode contar outra vez.
  final List<String> recent;

  /// Os duelos têm totais próprios: não entram nos dos níveis.
  final DuelStats duels;

  /// A contagem recomeçou porque o arquivo anterior estava ilegível, e a
  /// pessoa ainda não foi avisada.
  final bool restarted;

  LevelStats operator [](Difficulty d) => _levels[d] ?? LevelStats.empty;

  bool get isEmpty =>
      duels.isEmpty && Difficulty.values.every((d) => this[d].completed == 0);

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
      duels: duels,
      restarted: restarted,
    );
  }

  /// Soma o que o duelo já decidiu: o tempo de quem terminou e, com os dois
  /// resultados, a vitória ou a derrota. Pode ser chamado de novo com o mesmo
  /// duelo. Um empate não soma nada.
  GameStats recordDuel(Duel duel) => GameStats(
    levels: _levels,
    recent: recent,
    duels: duels._record(duel),
    restarted: restarted,
  );

  /// A pessoa já viu o aviso de [restarted].
  GameStats acknowledged() => restarted
      ? GameStats(levels: _levels, recent: recent, duels: duels)
      : this;

  /// As pistas do tabuleiro, em 81 dígitos (0 = vazia).
  static String _puzzleOf(GameSession s) => [
    for (final c in s.board.cells)
      if (c.isGiven) c.value else 0,
  ].join();

  @override
  bool operator ==(Object other) =>
      other is GameStats &&
      other.restarted == restarted &&
      other.duels == duels &&
      Difficulty.values.every((d) => other[d] == this[d]) &&
      other.recent.join(',') == recent.join(',');

  @override
  int get hashCode => Object.hash(
    restarted,
    duels,
    Object.hashAll([for (final d in Difficulty.values) this[d]]),
    Object.hashAll(recent),
  );
}
