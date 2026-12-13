import 'package:sudoku_engine/sudoku_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  group('Validator.isSolved', () {
    test('aceita uma solução correta', () {
      expect(Validator.isSolved(classicSolution), isTrue);
    });

    test('recusa tabuleiro incompleto', () {
      expect(Validator.isSolved(classicPuzzle), isFalse);
    });

    test('recusa repetição em linha, coluna ou bloco', () {
      final swapped = List<int>.of(classicSolution);
      // Troca dois números da mesma linha: as colunas passam a repetir.
      final a = swapped[0];
      swapped[0] = swapped[1];
      swapped[1] = a;
      expect(Validator.isSolved(swapped), isFalse);
    });

    test('recusa tabuleiro cheio de um número só', () {
      expect(Validator.isSolved(List<int>.filled(81, 5)), isFalse);
    });
  });

  group('Validator.isConsistent', () {
    test('aceita puzzle parcial sem repetições', () {
      expect(Validator.isConsistent(classicPuzzle), isTrue);
      expect(Validator.isConsistent(List<int>.filled(81, 0)), isTrue);
    });

    test('recusa repetição na linha', () {
      expect(
        Validator.isConsistent(List<int>.of(classicPuzzle)..[2] = 5),
        isFalse,
      );
    });

    test('recusa repetição na coluna', () {
      final grid = List<int>.filled(81, 0)
        ..[0] = 4
        ..[72] = 4;
      expect(Validator.isConsistent(grid), isFalse);
    });

    test('recusa repetição no bloco', () {
      final grid = List<int>.filled(81, 0)
        ..[0] = 7
        ..[20] = 7;
      expect(Validator.isConsistent(grid), isFalse);
    });
  });

  group('Validator.matchesSolution', () {
    test('aceita pistas iguais à solução', () {
      expect(Validator.matchesSolution(classicPuzzle, classicSolution), isTrue);
    });

    test('recusa pista diferente da solução', () {
      final grid = List<int>.of(classicPuzzle)..[2] = 1; // solução tem 4
      expect(Validator.matchesSolution(grid, classicSolution), isFalse);
    });
  });
}
