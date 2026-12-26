// Mede tempo, tentativas, falhas e distribuição de técnicas por nível.
// ignore_for_file: avoid_print
//
//   dart run tool/measure.dart [puzzles por nível] [nível]
//
// As faixas são as de lib/domain/entities/difficulty.dart, no app.
import 'dart:math';

import 'package:sudoku_engine/sudoku_engine.dart';

final profiles = {
  'facil': GenerationProfile(minClues: 36, maxClues: 40, maxScore: 1.5),
  'medio': GenerationProfile(
    minClues: 30,
    maxClues: 35,
    minScore: 2.3,
    maxScore: 2.8,
    minSteps: 2,
    stepsFrom: 2.3,
  ),
  'dificil': GenerationProfile(
    minClues: 26,
    maxClues: 31,
    minScore: 3,
    maxScore: 4.1,
    minSteps: 3,
    stepsFrom: 2.6,
  ),
  'especialista': GenerationProfile(
    minClues: 22,
    maxClues: 27,
    minScore: 4.2,
    maxScore: 6,
  ),
};

/// Tentativas do gerador antes de desistir.
const maxAttempts = 200;

void main(List<String> args) {
  final n = args.isEmpty ? 200 : int.parse(args.first);
  final only = args.length > 1 ? args[1] : null;
  const gen = Generator();
  for (final MapEntry(:key, :value) in profiles.entries) {
    if (only != null && key != only) continue;
    // Aquecimento.
    for (var s = 0; s < 20; s++) {
      gen.generate(value, random: Random(-s - 1), maxAttempts: 2000);
    }
    final times = <double>[];
    final attempts = <int>[];
    final hardest = <String, int>{};
    final clues = <int, int>{};
    var failures = 0;
    for (var seed = 0; seed < n; seed++) {
      // Uma tentativa por vez, com o mesmo Random, para poder contá-las.
      final rng = Random(seed);
      final sw = Stopwatch()..start();
      Puzzle? p;
      var tries = 0;
      while (p == null && tries < maxAttempts) {
        tries++;
        try {
          p = gen.generate(value, random: rng, maxAttempts: 1);
        } on GenerationException {
          continue;
        }
      }
      times.add(sw.elapsedMicroseconds / 1000);
      attempts.add(tries);
      if (p == null) {
        failures++;
        continue;
      }
      final h = p.rating!.hardest?.name ?? '-';
      hardest[h] = (hardest[h] ?? 0) + 1;
      clues[p.clueCount] = (clues[p.clueCount] ?? 0) + 1;
    }
    times.sort();
    attempts.sort();
    T pct<T>(List<T> l, double q) => l[(q * (l.length - 1)).round()];
    String ms(double v) => v.toStringAsFixed(1);
    print(
      '$key: mediana ${ms(pct(times, .5))} ms, p95 ${ms(pct(times, .95))}, '
      'p99 ${ms(pct(times, .99))}, máx ${ms(times.last)}; '
      'tentativas: mediana ${pct(attempts, .5)}, p95 ${pct(attempts, .95)}, '
      'máx ${attempts.last}; falhas $failures em $n',
    );
    final order = hardest.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final shares = [
      for (final e in order)
        '${e.key} ${(100 * e.value / n).toStringAsFixed(1)}%',
    ];
    print('  técnica mais difícil: ${shares.join(', ')}');
    final keys = clues.keys.toList()..sort();
    print('  pistas: ${keys.map((k) => '$k:${clues[k]}').join(' ')}');
  }
}
