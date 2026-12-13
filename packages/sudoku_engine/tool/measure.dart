// Mede tempo e distribuição de notas por nível.
// ignore_for_file: avoid_print
//
//   dart run tool/measure.dart [puzzles por nível]
import 'dart:math';

import 'package:sudoku_engine/sudoku_engine.dart';

final profiles = {
  'facil': GenerationProfile(minClues: 36, maxClues: 40, maxScore: 1.2),
  'medio': GenerationProfile(
    minClues: 30,
    maxClues: 35,
    minScore: 1.5,
    maxScore: 2.3,
  ),
  'dificil': GenerationProfile(
    minClues: 26,
    maxClues: 31,
    minScore: 2.6,
    maxScore: 4.1,
  ),
  'especialista': GenerationProfile(
    minClues: 22,
    maxClues: 27,
    minScore: 4.2,
    maxScore: 7,
  ),
};

void main(List<String> args) {
  final n = args.isEmpty ? 200 : int.parse(args.first);
  const gen = Generator();
  for (final MapEntry(:key, :value) in profiles.entries) {
    // Aquecimento.
    for (var s = 0; s < 20; s++) {
      gen.generate(value, random: Random(-s - 1));
    }
    final times = <double>[];
    final hardest = <String, int>{};
    final clues = <int, int>{};
    for (var seed = 0; seed < n; seed++) {
      final sw = Stopwatch()..start();
      final p = gen.generate(value, random: Random(seed));
      times.add(sw.elapsedMicroseconds / 1000);
      final h = p.rating!.hardest?.name ?? '-';
      hardest[h] = (hardest[h] ?? 0) + 1;
      clues[p.clueCount] = (clues[p.clueCount] ?? 0) + 1;
    }
    times.sort();
    double pct(double q) => times[(q * (times.length - 1)).round()];
    final avg = times.reduce((a, b) => a + b) / times.length;
    String ms(double v) => v.toStringAsFixed(2);
    print(
      '$key: média ${ms(avg)} ms, p95 ${ms(pct(.95))}, '
      'p99 ${ms(pct(.99))}, máx ${ms(times.last)}',
    );
    print('  técnica mais difícil: $hardest');
    final keys = clues.keys.toList()..sort();
    print('  pistas: ${keys.map((k) => '$k:${clues[k]}').join(' ')}');
  }
}
