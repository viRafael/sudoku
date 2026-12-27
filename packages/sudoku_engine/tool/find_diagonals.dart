// Gera os tabuleiros diagonais difíceis e escreve
// lib/src/diagonal_boards.dart.
//
//   dart run tool/find_diagonals.dart [segundos]
//
// Gerar um na hora leva 0,6 s num PC no Especialista, e o pior caso, vários
// segundos: num celular seria tempo demais.
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:sudoku_engine/sudoku_engine.dart';

const perLevel = 60;

const Map<String, ({double maxScore, double minScore, int minSteps})> levels = {
  'hard': (minScore: 3.0, maxScore: 4.1, minSteps: 2),
  'expert': (minScore: 4.2, maxScore: 6.0, minSteps: 1),
};

/// (técnica mais difícil, pistas)
List<(String, String)> search(String level, int seed, Duration time) {
  final random = Random(seed);
  final (:minScore, :maxScore, :minSteps) = levels[level]!;
  final profile = GenerationProfile(
    minClues: 18,
    maxClues: 26,
    minScore: minScore,
    maxScore: maxScore,
    minSteps: minSteps,
    stepsFrom: minScore,
    variant: Variant.diagonal,
  );
  final watch = Stopwatch()..start();
  final found = <(String, String)>[];
  while (watch.elapsed < time) {
    try {
      final puzzle = const Generator().generate(
        profile,
        random: random,
        maxAttempts: 1,
      );
      found.add((puzzle.rating!.hardest!.name, puzzle.givens.join()));
    } on GenerationException {
      continue;
    }
  }
  return found;
}

Future<void> main(List<String> args) async {
  final time = Duration(seconds: args.isEmpty ? 40 : int.parse(args.first));
  final workers = max(2, Platform.numberOfProcessors - 4);
  final results = await Future.wait([
    for (var i = 0; i < workers; i++)
      Isolate.run(() {
        final level = i.isEven ? 'hard' : 'expert';
        return (level, search(level, 4000 + i, time));
      }),
  ]);
  final out = StringBuffer('''
// Um tabuleiro por linha é mais fácil de conferir.
// ignore_for_file: lines_longer_than_80_chars

/// Tabuleiros diagonais prontos, gerados por tool/find_diagonals.dart.
const Map<String, List<String>> diagonalBoards = {
''');
  for (final level in levels.keys) {
    // Uma técnica de cada vez, para a mais comum não tomar a lista.
    final byTechnique = <String, List<String>>{};
    for (final (l, found) in results) {
      if (l != level) continue;
      for (final (t, board) in found) {
        (byTechnique[t] ??= []).add(board);
      }
    }
    final counts = byTechnique.map((k, v) => MapEntry(k, v.length));
    final kept = <String>[];
    while (kept.length < perLevel && byTechnique.isNotEmpty) {
      for (final t in [...byTechnique.keys]) {
        final list = byTechnique[t]!;
        if (kept.length < perLevel) kept.add(list.removeLast());
        if (list.isEmpty) byTechnique.remove(t);
      }
    }
    stdout.writeln('$level: ${kept.length} de $counts');
    out.writeln("  '$level': [");
    for (final board in kept..sort()) {
      out.writeln("    '$board',");
    }
    out.writeln('  ],');
  }
  out.writeln('};');
  File('lib/src/diagonal_boards.dart').writeAsStringSync('$out');
}
