import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/services/daily_puzzle_source.dart';

import '../../test/support/daily_reference.dart';

const Map<Difficulty, String> _names = {
  Difficulty.easy: 'Fácil',
  Difficulty.medium: 'Médio',
  Difficulty.hard: 'Difícil',
  Difficulty.expert: 'Especialista',
};

/// Tempo de gerar o desafio de vários dias de um nível.
final class DailyTiming {
  new(this.level, List<double> times, this.failures)
    : times = List.of(times)..sort();

  final Difficulty level;

  /// Em milissegundos, do menor para o maior.
  final List<double> times;
  final int failures;

  double _at(double q) => times[(q * (times.length - 1)).round()];

  double get median => _at(0.5);
  double get p95 => _at(0.95);

  /// A meta do plano para o A34.
  bool get ok => failures == 0 && p95 < 500;

  String get report =>
      '${_names[level]}: ${ok ? 'OK' : 'FORA DA META'} | '
      'mediana ${median.round()} ms | p95 ${p95.round()} ms | '
      'máx. ${times.last.round()} ms | falhas $failures em ${times.length}';
}

/// Gera [count] dias seguidos de [level], a partir do primeiro do calendário.
/// O tempo é o que a pessoa espera: inclui abrir o Isolate.
Future<DailyTiming> measureDaily(
  DailyPuzzleSource source,
  Difficulty level,
  int count,
) async {
  final times = <double>[];
  var failures = 0;
  final first = DailyDate.first.asDateTime;
  for (var i = 0; i < count; i++) {
    final date = DailyDate.of(first.add(Duration(days: i)));
    final watch = Stopwatch()..start();
    try {
      await source.generate(DailyPuzzle(date, level));
    } on Object {
      failures++;
    }
    times.add(watch.elapsedMicroseconds / 1000);
  }
  return DailyTiming(level, times, failures);
}

/// Os tabuleiros fixos que saíram diferentes neste aparelho; vazio se todos
/// forem iguais.
Future<List<String>> wrongBoards(DailyPuzzleSource source) async => [
  for (final (date, level, _, givens) in dailyBoards)
    if ((await source.generate(DailyPuzzle(DailyDate.tryParse(date)!, level)))
            .givens
            .join() !=
        givens)
      '$date ${_names[level]}',
];

int get fixedBoardCount => dailyBoards.length;
