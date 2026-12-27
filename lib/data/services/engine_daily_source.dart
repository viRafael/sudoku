import 'dart:isolate';

import 'package:sudoku/data/services/engine_puzzle_generator.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/services/daily_puzzle_source.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';
import 'package:sudoku_engine/sudoku_engine.dart' as engine;

/// Gera o tabuleiro do dia a partir da data e do nível, num Isolate.
///
/// Os sorteios saem de um só `StableRandom`, inclusive o que decide se o
/// Difícil tem teto de nota: nada depende do `Random` do Dart. O limite é de
/// tentativas, nunca de tempo, para um celular lento chegar ao mesmo tabuleiro.
class EngineDailySource implements DailyPuzzleSource {
  const new();

  @override
  Future<GeneratedPuzzle> generate(DailyPuzzle puzzle) => Isolate.run(() {
    final board = boardFor(puzzle);
    return GeneratedPuzzle(givens: board.givens, solution: board.solution);
  });

  /// Mudar esta conta muda os tabuleiros de todos os dias.
  static int _seedOf(DailyPuzzle p) => p.date.epochDay * 4 + p.level.index;

  /// O perfil sorteado para [puzzle] e o sorteio, pronto para gerar.
  static (engine.GenerationProfile, engine.StableRandom) _draw(
    DailyPuzzle puzzle,
  ) {
    final random = engine.StableRandom(_seedOf(puzzle));
    return (EnginePuzzleGenerator.drawProfile(puzzle.level, random), random);
  }

  /// Perfil do tabuleiro de [puzzle]: o do nível ou, em parte dos dias do
  /// Difícil, o que vai só até 3,8.
  static engine.GenerationProfile profileOf(DailyPuzzle puzzle) =>
      _draw(puzzle).$1;

  /// O tabuleiro de [puzzle], no Isolate atual.
  static engine.Puzzle boardFor(DailyPuzzle puzzle) {
    final (profile, random) = _draw(puzzle);
    return const engine.Generator().generate(
      profile,
      random: random,
      maxAttempts: EnginePuzzleGenerator.maxAttempts,
    );
  }
}
