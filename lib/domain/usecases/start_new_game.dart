import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';

/// Gera um puzzle do nível escolhido e salva a partida nova, substituindo a
/// anterior (a confirmação de descarte fica na interface, RF16).
class StartNewGame {
  const new(this._generator, this._repository);

  final PuzzleGenerator _generator;
  final GameRepository _repository;

  /// `Err` se a geração falhar. Uma falha ao salvar não impede a partida:
  /// o salvamento é repetido na próxima ação.
  Future<Result<GameSession>> call(Difficulty difficulty) async {
    final GeneratedPuzzle puzzle;
    try {
      puzzle = await _generator.generate(difficulty);
    } on Object catch (e, st) {
      return Err(e, st);
    }
    final session = GameSession.start(
      difficulty: difficulty,
      givens: puzzle.givens,
      solution: puzzle.solution,
      technique: puzzle.technique,
      variant: puzzle.variant,
    );
    await _repository.save(session);
    return Ok(session);
  }
}
