import 'dart:isolate';
import 'dart:math';

import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';
import 'package:sudoku_engine/sudoku_engine.dart' as engine;

/// Gera puzzles com o `sudoku_engine` num Isolate separado, para não travar a
/// interface (RNF05).
class EnginePuzzleGenerator implements PuzzleGenerator {
  const new({this.useIsolate = true});

  /// Desligado em testes de widget, onde o tempo é simulado.
  final bool useIsolate;

  @override
  Future<GeneratedPuzzle> generate(Difficulty difficulty) async {
    final profile = profileFor(difficulty);
    final seed = Random().nextInt(1 << 32);
    final puzzle = useIsolate
        ? await Isolate.run(() => _generate(profile, seed))
        : _generate(profile, seed);
    return GeneratedPuzzle(givens: puzzle.givens, solution: puzzle.solution);
  }

  /// Converte o nível do domínio no perfil do motor.
  static engine.GenerationProfile profileFor(Difficulty d) =>
      engine.GenerationProfile(
        minClues: d.minClues,
        maxClues: d.maxClues,
        techniques: switch (d.techniques) {
          RequiredTechniques.singlesOnly =>
            engine.TechniqueRequirement.singlesOnly,
          RequiredTechniques.any => engine.TechniqueRequirement.any,
          RequiredTechniques.beyondSingles =>
            engine.TechniqueRequirement.beyondSingles,
        },
      );

  static engine.Puzzle _generate(engine.GenerationProfile profile, int seed) =>
      const engine.Generator().generate(profile, random: Random(seed));
}
