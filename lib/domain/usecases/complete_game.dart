import 'package:meta/meta.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/repositories/stats_repository.dart';

/// Partida encerrada.
@immutable
final class CompletedGame {
  const new(this.session, this.cleared);

  /// Sessão final: tempo total somado e cronômetro parado.
  final GameSession session;

  /// Registro nas estatísticas e remoção do salvamento, que terminam depois.
  /// O resultado é o da remoção.
  final Future<Result<void>> cleared;
}

/// Encerra uma partida cujo tabuleiro acabou de ser completado.
///
/// - Soma ao tempo acumulado o trecho em curso e para a partida.
/// - Conta a partida nas estatísticas e **só então** apaga o salvamento. Se o
///   app morrer no meio, a partida volta como "em andamento" em vez de sumir
///   sem ser contada, e concluí-la de novo não conta outra vez
///   (`GameStats.recent`). Uma falha ao contar não impede a remoção.
/// - Sem o salvamento, a tela inicial não oferece "Continuar". O repositório
///   põe a remoção na fila depois de qualquer gravação em andamento (AR-02).
class CompleteGame {
  const new(this._repository, this._stats);

  final GameRepository _repository;
  final StatsRepository _stats;

  /// [running] é o tempo jogado desde a última retomada. Devolve `null`, sem
  /// apagar nada, se o tabuleiro ainda não estiver completo e correto.
  CompletedGame? call(GameSession session, Duration running) {
    if (!session.isCompleted) return null;
    final done = session.copyWith(
      elapsed: session.elapsed + running,
      isPaused: true,
    );
    return CompletedGame(done, _finish(done));
  }

  Future<Result<void>> _finish(GameSession done) async {
    await _stats.update((s) => s.record(done));
    return await _repository.clear();
  }
}
