import 'dart:math';

import 'package:sudoku/data/services/engine_puzzle_generator.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku_engine/sudoku_engine.dart';

/// O que medir: os quatro níveis do app e o Difícil com teto 3,8, em avaliação.
final Map<String, GenerationProfile> benchProfiles = {
  'Fácil': EnginePuzzleGenerator.profileFor(Difficulty.easy),
  'Médio': EnginePuzzleGenerator.profileFor(Difficulty.medium),
  'Difícil': EnginePuzzleGenerator.profileFor(Difficulty.hard),
  'Difícil, teto 3,8': GenerationProfile(
    minClues: Difficulty.hard.minClues,
    maxClues: Difficulty.hard.maxClues,
    minScore: Difficulty.hard.minScore,
    maxScore: 3.8,
    minSteps: Difficulty.hard.minSteps,
    stepsFrom: Difficulty.hard.stepsFrom,
  ),
  'Especialista': EnginePuzzleGenerator.profileFor(Difficulty.expert),
};

/// Resultado de um nível, em milissegundos.
final class BenchResult {
  new({
    required this.name,
    required this.first,
    required List<double> times,
    required this.failures,
    required this.hintMax,
  }) : times = List.of(times)..sort();

  final String name;

  /// Primeira geração, com o motor ainda frio.
  final double first;
  final List<double> times;

  /// Gerações que esgotaram as tentativas do gerador.
  final int failures;

  /// Dica explicada mais demorada, do começo ao fim de alguns tabuleiros.
  final double hintMax;

  double _at(double q) => times[(q * (times.length - 1)).round()];

  /// A meta do PRD (RNF05) é gerar em menos de 1 segundo.
  bool get ok => failures == 0 && _at(0.95) < 1000;

  String get report =>
      '$name: ${ok ? 'OK' : 'FORA DA META'}\n'
      '  mediana ${_ms(_at(0.5))} | p95 ${_ms(_at(0.95))} | '
      'máx. ${_ms(times.last)}\n'
      '  falhas $failures em ${times.length} | primeira ${_ms(first)} | '
      'dica máx. ${_ms(hintMax)}';

  static String _ms(double v) => '${v.toStringAsFixed(v < 10 ? 1 : 0)} ms';
}

/// Gera [count] tabuleiros do nível [name], com as sementes 0, 1, 2…, as mesmas
/// de `packages/sudoku_engine/tool/measure.dart`: o PC e o celular fazem o mesmo
/// trabalho.
BenchResult measure(String name, int count) {
  final profile = benchProfiles[name]!;
  final times = <double>[];
  var failures = 0;
  var hintMax = 0.0;
  for (var seed = 0; seed < count; seed++) {
    final watch = Stopwatch()..start();
    Puzzle? puzzle;
    try {
      puzzle = const Generator().generate(profile, random: Random(seed));
    } on GenerationException {
      failures++;
    }
    times.add(watch.elapsedMicroseconds / 1000);
    if (puzzle != null && seed < 10) {
      hintMax = max(hintMax, _slowestHint(puzzle));
    }
  }
  return BenchResult(
    name: name,
    first: times.first,
    times: times,
    failures: failures,
    hintMax: hintMax,
  );
}

double _slowestHint(Puzzle puzzle) {
  final cells = List<int>.of(puzzle.givens);
  var slowest = 0.0;
  while (cells.contains(0)) {
    final watch = Stopwatch()..start();
    final steps = const Rater().explain(cells);
    slowest = max(slowest, watch.elapsedMicroseconds / 1000);
    final placed = steps?.last.placement;
    if (placed == null) break;
    cells[placed.cell] = placed.value;
  }
  return slowest;
}
