import 'dart:math';

import 'package:sudoku_engine/src/training_boards.dart';
import 'package:sudoku_engine/sudoku_engine.dart';
import 'package:test/test.dart';

void main() {
  test('toda técnica tem tabuleiros, menos a contradição', () {
    expect(trainingBoards.keys, Trainer.techniques);
    expect(Trainer.techniques, isNot(contains(Technique.contradiction)));
    for (final boards in trainingBoards.values) {
      expect(boards.toSet(), hasLength(greaterThanOrEqualTo(6)));
    }
  });

  test('nenhum tabuleiro guardado se resolve sem a técnica dele', () {
    for (final MapEntry(key: t, value: boards) in trainingBoards.entries) {
      for (final board in boards) {
        final givens = [for (final ch in board.split('')) int.parse(ch)];
        expect(const Solver().hasUniqueSolution(givens), isTrue);
        expect(Trainer.teaches(givens, t), isTrue, reason: '${t.name} $board');
        final rating = const Rater().rate(givens, upTo: Technique.xyChain);
        expect(rating.isSolved, isTrue, reason: '${t.name} $board');
      }
    }
  });

  test('embaralhado, continua pedindo a técnica', () {
    final random = Random(3);
    for (final t in Trainer.techniques) {
      final seen = <String>{};
      for (var i = 0; i < 10; i++) {
        final puzzle = const Trainer().boardFor(t, random: random);
        expect(Trainer.teaches(puzzle.givens, t), isTrue, reason: t.name);
        seen.add(puzzle.givens.join());
      }
      expect(seen, hasLength(10));
    }
  });
}
