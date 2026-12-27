import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/daily_progress.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';

/// Guarda o desafio diário: os níveis concluídos e as partidas em andamento.
abstract interface class DailyRepository {
  /// Os dias concluídos, vazio se não houver nada, ou `Err` se a leitura
  /// falhar.
  Future<Result<DailyProgress>> load();

  /// Marca [puzzle] como concluído quando [after] terminar. Um [load] pedido
  /// depois desta chamada já espera a marca.
  Future<Result<void>> complete(
    DailyPuzzle puzzle, {
    required Future<void> after,
  });

  /// A pessoa viu o aviso de [DailyProgress.restarted].
  Future<Result<void>> acknowledgeRestart();

  /// Níveis de [date] com partida guardada.
  Future<Set<Difficulty>> savedOn(DailyDate date);

  /// Onde fica a partida de [puzzle]. Cada uma tem o seu arquivo, e o mesmo
  /// tabuleiro devolve sempre o mesmo repositório, com uma só fila de gravação.
  GameRepository gameOf(DailyPuzzle puzzle);
}
