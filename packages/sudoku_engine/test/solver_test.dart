import 'dart:math';

import 'package:sudoku_engine/sudoku_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  const solver = Solver();

  group('Solver.solve', () {
    test('resolve um puzzle clássico', () {
      expect(solver.solve(classicPuzzle), classicSolution);
    });

    test('resolve um puzzle de 17 pistas', () {
      final solution = solver.solve(seventeenClues);
      expect(solution, isNotNull);
      expect(Validator.isSolved(solution!), isTrue);
      expect(Validator.matchesSolution(seventeenClues, solution), isTrue);
    });

    test('devolve o próprio tabuleiro quando já está completo', () {
      expect(solver.solve(classicSolution), classicSolution);
    });

    test('devolve null quando as pistas se contradizem', () {
      final grid = List<int>.of(classicPuzzle)..[2] = 5; // dois 5 na linha 0
      expect(solver.solve(grid), isNull);
    });

    test('devolve null quando não há solução sem conflito aparente', () {
      // Linha 0 sem conflitos diretos, mas a célula 8 fica sem candidatos:
      // 1–8 na linha e 9 na mesma coluna, mais abaixo.
      final grid = List<int>.filled(81, 0);
      for (var c = 0; c < 8; c++) {
        grid[c] = c + 1;
      }
      grid[9 * 4 + 8] = 9;
      expect(solver.solve(grid), isNull);
    });

    test('com Random gera soluções completas e variadas', () {
      final empty = List<int>.filled(81, 0);
      final a = solver.solve(empty, random: Random(1))!;
      final b = solver.solve(empty, random: Random(2))!;
      expect(Validator.isSolved(a), isTrue);
      expect(Validator.isSolved(b), isTrue);
      expect(a, isNot(equals(b)));
    });

    test('com a mesma semente o resultado se repete', () {
      final empty = List<int>.filled(81, 0);
      expect(
        solver.solve(empty, random: Random(42)),
        solver.solve(empty, random: Random(42)),
      );
    });

    test('não altera a lista recebida', () {
      final grid = List<int>.of(classicPuzzle);
      solver.solve(grid);
      expect(grid, classicPuzzle);
    });

    test('rejeita tabuleiros com formato inválido', () {
      expect(() => solver.solve([1, 2, 3]), throwsArgumentError);
      expect(
        () => solver.solve(List<int>.filled(81, 0)..[0] = 10),
        throwsArgumentError,
      );
    });
  });

  group('Solver.countSolutions', () {
    test('conta 1 para puzzles de solução única', () {
      expect(solver.countSolutions(classicPuzzle), 1);
      expect(solver.countSolutions(seventeenClues), 1);
      expect(solver.hasUniqueSolution(classicPuzzle), isTrue);
    });

    test('para no limite quando há várias soluções', () {
      final empty = List<int>.filled(81, 0);
      expect(solver.countSolutions(empty), 2);
      expect(solver.countSolutions(empty, limit: 5), 5);
      expect(solver.hasUniqueSolution(empty), isFalse);
    });

    test('detecta ambiguidade ao remover uma pista essencial', () {
      // Remover pistas até perder a unicidade.
      final grid = List<int>.of(classicPuzzle);
      var removed = 0;
      for (var i = 0; i < 81 && solver.hasUniqueSolution(grid); i++) {
        if (grid[i] != 0) {
          grid[i] = 0;
          removed++;
        }
      }
      expect(removed, greaterThan(0));
      expect(solver.countSolutions(grid), 2);
    });

    test('conta 0 quando não há solução', () {
      final grid = List<int>.of(classicPuzzle)..[2] = 5;
      expect(solver.countSolutions(grid), 0);
    });

    test('rejeita limite menor que 1', () {
      expect(
        () => solver.countSolutions(classicPuzzle, limit: 0),
        throwsArgumentError,
      );
    });
  });

  group('Solver.countSolutionsWithin', () {
    test('responde como countSolutions quando os passos bastam', () {
      final twoSolutions = List<int>.filled(81, 0);
      final contradiction = List<int>.of(classicPuzzle)..[2] = 5;
      for (final grid in [
        classicPuzzle,
        seventeenClues,
        classicSolution,
        twoSolutions,
        contradiction,
      ]) {
        expect(
          solver.countSolutionsWithin(grid, maxSteps: 200000),
          solver.countSolutions(grid),
        );
      }
    });

    test('devolve null quando os passos acabam antes da resposta', () {
      expect(solver.countSolutionsWithin(classicPuzzle, maxSteps: 3), isNull);
    });

    test('para logo num tabuleiro que levaria muito tempo', () {
      // Sem contradição aparente e sem solução: a busca completa não acaba
      // num tempo razoável.
      final hard = parse('''
        .....5.8.
        ...6.1.43
        .........
        .1.5.....
        ...1.6...
        3.......5
        53.....61
        ........4
        .........
      ''');
      final watch = Stopwatch()..start();
      expect(solver.countSolutionsWithin(hard, maxSteps: 200000), isNull);
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });
  });
}
