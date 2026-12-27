// Gera os quatro níveis de todas as datas do desafio diário até 2035 e confere
// cada tabuleiro. Compilado, leva uns três minutos num PC:
//
//   dart compile exe tool/daily/check_dates.dart -o /tmp/check_dates
//   /tmp/check_dates
//
// Falha se alguma data não gerar, sair da faixa do nível, tiver mais de uma
// solução, exigir contradição, repetir um tabuleiro ou mudar de tabuleiro em
// relação a test/support/daily_reference.dart.
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';

import '../../test/support/daily_checks.dart';
import '../../test/support/daily_reference.dart';

typedef _Month = ({int year, int hash, Set<String> boards, List<String> bad});

_Month _checkMonth(DailyDate start) {
  final bad = <String>[];
  final boards = <String>{};
  var hash = 0;
  for (var day = 1; day <= start.daysInMonth; day++) {
    for (final level in Difficulty.values) {
      final puzzle = DailyPuzzle(start.withDay(day), level);
      final (:givens, :problem) = checkDaily(puzzle);
      if (problem != null) bad.add('$puzzle: $problem');
      boards.add(givens);
      hash = foldBoard(hash, givens);
    }
  }
  return (year: start.year, hash: hash, boards: boards, bad: bad);
}

Future<void> main() async {
  final watch = Stopwatch()..start();
  final months = [
    for (var m = DailyDate.first; m.year <= lastCheckedYear; m = m.addMonths(1))
      m,
  ];
  final results = List<_Month?>.filled(months.length, null);
  var next = 0;
  // Um processador fica livre para o resto do computador.
  await Future.wait([
    for (var w = 0; w < max(1, Platform.numberOfProcessors - 1); w++)
      () async {
        while (next < months.length) {
          final i = next++;
          final month = months[i];
          results[i] = await Isolate.run(() => _checkMonth(month));
        }
      }(),
  ]);

  final bad = <String>[];
  final boards = <String>{};
  final hashes = <int, int>{};
  var total = 0;
  for (final r in results.nonNulls) {
    bad.addAll(r.bad);
    boards.addAll(r.boards);
    total += r.boards.length;
    hashes.update(
      r.year,
      (h) => foldHash(h, r.hash),
      ifAbsent: () => foldHash(0, r.hash),
    );
  }
  if (boards.length != total) bad.add('há tabuleiros repetidos');
  stdout.writeln(
    '$total tabuleiros, de ${months.first} a $lastCheckedYear-12-31, '
    'em ${watch.elapsed.inSeconds} s',
  );
  for (final MapEntry(key: year, value: hash) in hashes.entries) {
    final expected = yearHashes[year];
    stdout.writeln('  $year: $hash,');
    if (hash != expected) bad.add('$year: soma $hash, esperada $expected');
  }
  if (bad.isEmpty) {
    stdout.writeln('ok');
  } else {
    stderr.writeln(bad.join('\n'));
    exitCode = 1;
  }
}
