import 'dart:math';

import 'package:sudoku_engine/src/diagonal_boards.dart';
import 'package:sudoku_engine/sudoku_engine.dart';
import 'package:test/test.dart';

/// Confere que o puzzle tem solução única e que nenhuma técnica tira dela um
/// número certo.
void _check(Puzzle puzzle, {double maxScore = 6}) {
  final v = puzzle.variant;
  final reason = '${v.name} ${puzzle.givens.join()}';
  expect(
    Validator.isSolved(puzzle.solution, variant: v),
    isTrue,
    reason: reason,
  );
  expect(
    Solver(variant: v).hasUniqueSolution(puzzle.givens),
    isTrue,
    reason: reason,
  );
  final rating = Rater(variant: v).rateChecked(puzzle.givens, puzzle.solution);
  expect(rating.isSolved, isTrue, reason: reason);
  expect(rating.score, lessThanOrEqualTo(maxScore), reason: reason);
}

void main() {
  test('geometria: unidades e vizinhos', () {
    final mini = Variant.mini.layout;
    expect(mini.units, hasLength(18));
    // Segundo bloco: linhas 1 e 2, colunas 4 a 6.
    expect(mini.units[13], [3, 4, 5, 9, 10, 11]);
    expect(mini.peers[0], hasLength(12));
    final diagonal = Variant.diagonal.layout;
    expect(diagonal.units, hasLength(29));
    expect(diagonal.units[27].take(3), [0, 10, 20]);
    expect(diagonal.units[28].take(3), [8, 16, 24]);
    // O centro vê as duas diagonais.
    expect(diagonal.peers[40], hasLength(32));
    expect(Variant.classic.layout.units, hasLength(27));
  });

  test('a diagonal repetida não é solução', () {
    final classic = const Solver().solve(List.filled(81, 0))!;
    expect(Validator.isSolved(classic), isTrue);
    expect(Validator.isSolved(classic, variant: Variant.diagonal), isFalse);
  });

  for (final (v, min, max) in [
    (Variant.mini, 8, 16),
    (Variant.diagonal, 20, 34),
  ]) {
    test('${v.name}: gerados com técnicas que nunca erram', () {
      final random = Random(11);
      for (var i = 0; i < 60; i++) {
        final puzzle = const Generator().generate(
          GenerationProfile(
            minClues: min,
            maxClues: max,
            maxScore: 6,
            variant: v,
          ),
          random: random,
        );
        _check(puzzle);
        final steps = Rater(variant: v).explain(puzzle.givens)!;
        final placed = steps.last.placement!;
        expect(puzzle.solution[placed.cell], placed.value);
      }
    });
  }

  test('diagonais prontas: únicas, sem contradição e no nível delas', () {
    for (final MapEntry(key: level, value: boards) in diagonalBoards.entries) {
      expect(boards.toSet(), hasLength(60));
      for (final board in boards) {
        final givens = [for (final ch in board.split('')) int.parse(ch)];
        const solver = Solver(variant: Variant.diagonal);
        final puzzle = Puzzle(
          givens: givens,
          solution: solver.solve(givens)!,
          variant: Variant.diagonal,
        );
        _check(puzzle, maxScore: level == 'hard' ? 4.1 : 6);
      }
      final random = Random(2);
      for (var i = 0; i < 20; i++) {
        _check(DiagonalStock.draw(level, random: random));
      }
    }
  });
}
