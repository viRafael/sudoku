import 'dart:isolate';
import 'dart:math';

import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';
import 'package:sudoku_engine/sudoku_engine.dart' as engine;

/// Gera puzzles com o `sudoku_engine` num Isolate separado, para não travar a
/// interface (RNF05).
class EnginePuzzleGenerator implements PuzzleGenerator {
  const new({this.useIsolate = true});

  /// Rodadas de geração antes de desistir, cada uma com as 200 tentativas do
  /// motor. Há limite para um defeito não virar uma espera sem fim.
  static const maxRounds = 10;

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
        minScore: d.minScore,
        maxScore: d.maxScore,
        minSteps: d.minSteps,
        stepsFrom: d.stepsFrom,
      );

  static engine.Puzzle _generate(engine.GenerationProfile profile, int seed) {
    // O mesmo Random em todas as rodadas: cada uma tenta grades novas.
    final random = Random(seed);
    return inRounds(
      () => const engine.Generator().generate(profile, random: random),
    );
  }

  /// Repete [round] enquanto ela esgotar as tentativas, até [maxRounds] vezes.
  /// Na última, deixa a exceção passar. Outros erros passam na hora.
  @visibleForTesting
  static T inRounds<T>(T Function() round) {
    for (var n = 1; ; n++) {
      try {
        return round();
      } on engine.GenerationException {
        if (n >= maxRounds) rethrow;
      }
    }
  }
}
