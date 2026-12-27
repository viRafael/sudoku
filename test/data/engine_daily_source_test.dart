import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/services/engine_daily_source.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';

import '../support/daily_checks.dart';
import '../support/daily_reference.dart';

/// Todas as datas até 2035 são conferidas por `tool/daily/check_dates.dart`,
/// que o CI roda compilado. Aqui ficam os valores fixos e uma amostra.
void main() {
  test('os tabuleiros de referência não mudaram', () async {
    for (final (date, level, maxScore, givens) in dailyBoards) {
      final puzzle = DailyPuzzle(DailyDate.tryParse(date)!, level);
      final board = await const EngineDailySource().generate(puzzle);
      expect(board.givens.join(), givens, reason: '$puzzle');
      expect(
        EngineDailySource.profileOf(puzzle).maxScore,
        maxScore,
        reason: '$puzzle',
      );
    }
  });

  test('há referências de Difícil com e sem o teto de 3,8', () {
    final caps = {
      for (final (_, level, maxScore, _) in dailyBoards)
        if (level == Difficulty.hard) maxScore,
    };
    expect(caps, {3.8, 4.1});
  });

  test('perto de 30% dos dias o Difícil tem o teto', () {
    var capped = 0;
    var days = 0;
    for (var m = DailyDate.first; m.year <= 2035; m = m.addMonths(1)) {
      for (var d = 1; d <= m.daysInMonth; d++) {
        days++;
        final puzzle = DailyPuzzle(m.withDay(d), Difficulty.hard);
        if (EngineDailySource.profileOf(puzzle).maxScore == 3.8) capped++;
      }
    }
    expect(capped / days, closeTo(0.3, 0.03));
  });

  test('uma amostra de datas gera os quatro níveis dentro das faixas', () {
    final boards = <String>{};
    var count = 0;
    for (var m = DailyDate.first; m.year <= 2035; m = m.addMonths(6)) {
      for (final level in Difficulty.values) {
        final puzzle = DailyPuzzle(m.withDay(m.daysInMonth), level);
        final (:givens, :problem) = checkDaily(puzzle);
        expect(problem, isNull, reason: '$puzzle');
        boards.add(givens);
        count++;
      }
    }
    expect(boards, hasLength(count));
  });

  // O motor tem o seu próprio teste (stable_random_test).
  test('o diário só sorteia com o StableRandom', () {
    final code = File('lib/data/services/engine_daily_source.dart')
        .readAsLinesSync()
        .where((l) => !l.trimLeft().startsWith('//'))
        .join('\n');
    expect(code, isNot(contains('dart:math')));
    expect(code, isNot(contains('shuffle')));
    expect(RegExp(r'Random\(').allMatches(code), hasLength(1));
    expect(code, contains('engine.StableRandom(_seedOf(puzzle))'));
  });
}
