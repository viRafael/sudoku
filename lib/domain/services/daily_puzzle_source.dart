import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';

/// Tabuleiros do desafio diário.
abstract interface class DailyPuzzleSource {
  /// O tabuleiro de [puzzle], sempre o mesmo em todos os celulares com a mesma
  /// versão do app. Lança uma exceção se não conseguir gerar.
  Future<GeneratedPuzzle> generate(DailyPuzzle puzzle);
}
