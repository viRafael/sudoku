import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/services/mode_puzzles.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';
import 'package:sudoku_engine/sudoku_engine.dart' as engine;

/// Tabuleiros dos modos, com o `sudoku_engine`.
class EngineModePuzzles implements ModePuzzles {
  const new();

  @override
  PuzzleGenerator training(HintTechnique technique) => _Training(technique);

  @override
  List<int> example(HintTechnique technique) =>
      engine.Trainer.exampleOf(_engineOf(technique));

  static engine.Technique _engineOf(HintTechnique t) =>
      engine.Technique.values.byName(t.name);
}

/// Na thread da interface: sai de uma lista pronta e leva poucos
/// milissegundos.
class _Training implements PuzzleGenerator {
  const new(this.technique);

  final HintTechnique technique;

  @override
  Future<GeneratedPuzzle> generate(Difficulty difficulty) async {
    final puzzle = const engine.Trainer().boardFor(
      EngineModePuzzles._engineOf(technique),
    );
    return GeneratedPuzzle(
      givens: puzzle.givens,
      solution: puzzle.solution,
      technique: technique,
    );
  }
}
