import 'dart:isolate';
import 'dart:math';

import 'package:sudoku/data/services/engine_puzzle_generator.dart';
import 'package:sudoku/data/services/engine_technique_finder.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/domain/services/mode_puzzles.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';
import 'package:sudoku_engine/sudoku_engine.dart' as engine;

/// Tabuleiros dos modos, com o `sudoku_engine`.
class EngineModePuzzles implements ModePuzzles {
  const new({this.useIsolate = true});

  /// Desligado em testes de widget, onde o tempo é simulado.
  final bool useIsolate;

  @override
  PuzzleGenerator training(HintTechnique technique) => _Training(technique);

  @override
  PuzzleGenerator variant(Variant variant) =>
      EngineVariantGenerator(variant, useIsolate: useIsolate);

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

/// Gera o mini e a diagonal num Isolate. Os níveis difíceis da diagonal saem
/// de uma lista pronta (D163).
class EngineVariantGenerator implements PuzzleGenerator {
  const new(this.variant, {this.useIsolate = true});

  final Variant variant;
  final bool useIsolate;

  /// Só o tempo limita: no mini, a maioria das tentativas é barata e falha.
  static const int _attempts = 1000000;

  /// Pistas, notas e passos de cada nível, medidos em 200 tabuleiros. `null`
  /// se o nível não é gerado na hora.
  static engine.GenerationProfile? profileFor(Variant variant, Difficulty d) {
    engine.GenerationProfile profile(
      (int, int) clues,
      (double, double) score, [
      int steps = 0,
    ]) => engine.GenerationProfile(
      minClues: clues.$1,
      maxClues: clues.$2,
      minScore: score.$1,
      maxScore: score.$2,
      minSteps: steps,
      stepsFrom: score.$1,
      variant: EngineTechniqueFinder.engineVariant(variant),
    );
    return switch ((variant, d)) {
      (Variant.mini, Difficulty.easy) => profile((16, 20), (0, 1.5)),
      (Variant.mini, Difficulty.medium) => profile((12, 15), (2.3, 2.8), 1),
      (Variant.mini, Difficulty.hard) => profile((8, 12), (3, 4.1), 1),
      (Variant.diagonal, Difficulty.easy) => profile((32, 38), (0, 1.5)),
      (Variant.diagonal, Difficulty.medium) => profile((24, 30), (2.3, 2.8), 2),
      _ => null,
    };
  }

  @override
  Future<GeneratedPuzzle> generate(Difficulty difficulty) async {
    final seed = Random().nextInt(1 << 32);
    final (variant, level) = (this.variant, difficulty);
    final puzzle = useIsolate
        ? await Isolate.run(() => boardFor(variant, level, seed))
        : boardFor(variant, level, seed);
    return GeneratedPuzzle(
      givens: puzzle.givens,
      solution: puzzle.solution,
      variant: variant,
    );
  }

  /// O tabuleiro de [seed], no Isolate atual.
  static engine.Puzzle boardFor(Variant variant, Difficulty level, int seed) {
    if (profileFor(variant, level) case final profile?) {
      return EnginePuzzleGenerator.generateWithin(
        EnginePuzzleGenerator.timeLimit,
        profile,
        seed,
        attempts: _attempts,
      );
    }
    if (variant != Variant.diagonal) {
      throw ArgumentError.value(level, 'level', 'não existe em $variant');
    }
    return engine.DiagonalStock.draw(level.name, random: Random(seed));
  }
}
