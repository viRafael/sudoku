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

  /// Tentativas antes de desistir: 10 rodadas das 200 do motor.
  static const int maxAttempts = 10 * 200;

  /// Tempo total antes de desistir, mesmo sobrando tentativas.
  static const Duration timeLimit = Duration(seconds: 10);

  /// Desligado em testes de widget, onde o tempo é simulado.
  final bool useIsolate;

  @override
  Future<GeneratedPuzzle> generate(Difficulty difficulty) async {
    final random = Random();
    final profile = drawProfile(difficulty, random);
    final seed = random.nextInt(1 << 32);
    final puzzle = useIsolate
        ? await Isolate.run(() => _generate(profile, seed))
        : _generate(profile, seed);
    return GeneratedPuzzle(givens: puzzle.givens, solution: puzzle.solution);
  }

  /// Perfil da próxima partida: o do nível ou, na parte sorteada, o com teto.
  static engine.GenerationProfile drawProfile(Difficulty d, Random random) =>
      profileFor(d, capped: random.nextDouble() < d.cappedShare);

  /// Converte o nível do domínio no perfil do motor. O teto só muda a nota
  /// máxima; os outros filtros são os mesmos.
  static engine.GenerationProfile profileFor(
    Difficulty d, {
    bool capped = false,
  }) => engine.GenerationProfile(
    minClues: d.minClues,
    maxClues: d.maxClues,
    minScore: d.minScore,
    maxScore: capped ? d.cappedMaxScore : d.maxScore,
    minSteps: d.minSteps,
    stepsFrom: d.stepsFrom,
  );

  static engine.Puzzle _generate(engine.GenerationProfile profile, int seed) =>
      generateWithin(timeLimit, profile, seed);

  /// Gera um puzzle em no máximo [limit], mais a tentativa em andamento.
  static engine.Puzzle generateWithin(
    Duration limit,
    engine.GenerationProfile profile,
    int seed, {
    int attempts = maxAttempts,
  }) {
    // O mesmo Random em todas as tentativas: cada uma usa uma grade nova.
    final random = Random(seed);
    final watch = Stopwatch()..start();
    return retry(
      // Uma tentativa por vez, para conferir o tempo entre elas.
      () => const engine.Generator().generate(
        profile,
        random: random,
        maxAttempts: 1,
      ),
      canContinue: () => watch.elapsed < limit,
      attempts: attempts,
    );
  }

  /// Repete [attempt] enquanto ela falhar na geração, até [attempts] vezes
  /// ou até [canContinue] negar; aí deixa a exceção passar. Outros erros passam
  /// na hora.
  @visibleForTesting
  static T retry<T>(
    T Function() attempt, {
    required bool Function() canContinue,
    int attempts = maxAttempts,
  }) {
    for (var n = 1; ; n++) {
      try {
        return attempt();
      } on engine.GenerationException {
        if (n >= attempts || !canContinue()) rethrow;
      }
    }
  }
}
