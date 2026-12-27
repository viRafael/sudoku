import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/game_stats.dart';

/// Guarda as estatísticas do jogador.
abstract interface class StatsRepository {
  /// Estatísticas salvas, vazias se não houver nada, ou `Err` se a leitura
  /// falhar.
  Future<Result<GameStats>> load();

  /// Lê, aplica [change] e grava, sem deixar outra operação entrar no meio.
  /// Se a leitura falhar, devolve `Err` e não grava nada.
  Future<Result<void>> update(GameStats Function(GameStats current) change);
}
