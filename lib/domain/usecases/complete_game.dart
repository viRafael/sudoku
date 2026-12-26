import 'package:meta/meta.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';

/// Partida encerrada.
@immutable
final class CompletedGame {
  const new(this.session, this.cleared);

  /// Sessão final: tempo total somado e cronômetro parado.
  final GameSession session;

  /// Remoção do salvamento, que termina depois.
  final Future<Result<void>> cleared;
}

/// Encerra uma partida cujo tabuleiro acabou de ser completado.
///
/// - Soma ao tempo acumulado o trecho em curso e para a partida.
/// - Apaga o salvamento, para que a tela inicial não ofereça "Continuar". O
///   repositório põe a remoção na fila depois de qualquer gravação em
///   andamento (AR-02).
class CompleteGame {
  const new(this._repository);

  final GameRepository _repository;

  /// [running] é o tempo jogado desde a última retomada. Devolve `null`, sem
  /// apagar nada, se o tabuleiro ainda não estiver completo e correto.
  CompletedGame? call(GameSession session, Duration running) {
    if (!session.isCompleted) return null;
    return CompletedGame(
      session.copyWith(elapsed: session.elapsed + running, isPaused: true),
      _repository.clear(),
    );
  }
}
