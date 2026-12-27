// Procura os tabuleiros do treino e escreve lib/src/training_boards.dart.
//
//   dart run tool/find_training.dart [segundos] [semente]
//
// Junta aos que já estão no arquivo; outra semente acha outros.
//
// Cada um já começa onde só a técnica dele avança: o que as outras resolvem
// entra como pista.
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:sudoku_engine/src/training_boards.dart';
import 'package:sudoku_engine/sudoku_engine.dart';

/// Tabuleiros guardados de cada técnica.
const perTechnique = 12;

typedef Found = Map<Technique, List<(int, String)>>;

Found search(int seed, Duration time) {
  final random = Random(seed);
  const rater = Rater();
  final found = <Technique, List<(int, String)>>{};
  final watch = Stopwatch()..start();
  while (watch.elapsed < time) {
    final Puzzle puzzle;
    try {
      puzzle = const Generator().generate(
        GenerationProfile(
          minClues: 22,
          maxClues: 30,
          minScore: 3,
          maxScore: Technique.xyChain.score,
        ),
        random: random,
        maxAttempts: 1,
      );
    } on GenerationException {
      continue;
    }
    for (final t in Trainer.techniques) {
      if (!Trainer.familyOf(t).any(puzzle.rating!.steps.containsKey)) continue;
      final list = found[t] ??= [];
      if (list.length >= perTechnique * 3) continue;
      final start = rater.fillWithout(puzzle.givens, Trainer.familyOf(t));
      if (start == null || !start.contains(0)) continue;
      final steps = rater.explain(start);
      if (steps == null || steps.length > 4) continue;
      if (!rater.rate(start, upTo: Technique.xyChain).isSolved) continue;
      // A técnica é a primeira coisa a ver: nada antes a esconde.
      if (!Trainer.familyOf(t).contains(steps.first.technique)) continue;
      list.add((steps.length, start.join()));
    }
  }
  return found;
}

Future<void> main(List<String> args) async {
  final time = Duration(seconds: args.isEmpty ? 40 : int.parse(args.first));
  final seed = args.length < 2 ? 2027 : int.parse(args[1]);
  final workers = max(1, Platform.numberOfProcessors - 4);
  final results = await Future.wait([
    for (var i = 0; i < workers; i++) Isolate.run(() => search(seed + i, time)),
  ]);
  final out = StringBuffer('''
// Um tabuleiro por linha é mais fácil de conferir.
// ignore_for_file: lines_longer_than_80_chars

import 'package:sudoku_engine/src/rater.dart';

/// Tabuleiros do treino, achados por tool/find_training.dart. Cada um começa
/// onde só a técnica dele avança.
const Map<Technique, List<String>> trainingBoards = {
''');
  for (final t in Trainer.techniques) {
    final all =
        {
            for (final board in trainingBoards[t] ?? const <String>[])
              (
                const Rater().explain([
                  for (final ch in board.split('')) int.parse(ch),
                ])!.length,
                board,
              ),
            for (final r in results) ...?r[t],
          }.toList()
          ..sort((a, b) => a.$1 != b.$1 ? a.$1 - b.$1 : a.$2.compareTo(b.$2));
    final kept = all.take(perTechnique).toList();
    stdout.writeln(
      '${t.name}: ${all.length} achados, '
      'notas ${[for (final (n, _) in kept) n].join(' ')}',
    );
    out.writeln('  Technique.${t.name}: [');
    for (final (_, board) in kept) {
      out.writeln("    '$board',");
    }
    out.writeln('  ],');
  }
  out.writeln('};');
  File('lib/src/training_boards.dart').writeAsStringSync('$out');
}
