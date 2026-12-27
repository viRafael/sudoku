import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/variant.dart';

/// Pistas e solução de um puzzle novo.
@immutable
final class GeneratedPuzzle {
  new({
    required List<int> givens,
    required List<int> solution,
    this.technique,
    this.variant = Variant.classic,
  }) : givens = List<int>.unmodifiable(givens),
       solution = List<int>.unmodifiable(solution);

  final List<int> givens;
  final List<int> solution;

  /// A técnica que ele treina, ou `null` fora do treino.
  final HintTechnique? technique;

  final Variant variant;
}

/// Gera puzzles de solução única para um nível.
abstract interface class PuzzleGenerator {
  /// Lança uma exceção se não conseguir gerar.
  Future<GeneratedPuzzle> generate(Difficulty difficulty);
}
