import 'package:sudoku_engine/sudoku_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  const rater = Rater();

  test('o puzzle clássico se resolve só com singles', () {
    expect(rater.solvableWithSingles(classicPuzzle), isTrue);
  });

  test('reconhece puzzle que exige mais que singles', () {
    expect(rater.solvableWithSingles(needsMoreThanSingles), isFalse);
  });

  test('tabuleiro vazio não se resolve com singles', () {
    expect(rater.solvableWithSingles(List<int>.filled(81, 0)), isFalse);
  });

  test('tabuleiro completo já está resolvido', () {
    expect(rater.solvableWithSingles(classicSolution), isTrue);
  });

  test('não altera a lista recebida', () {
    final grid = List<int>.of(classicPuzzle);
    rater.solvableWithSingles(grid);
    expect(grid, classicPuzzle);
  });
}
