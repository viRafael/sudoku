import 'dart:math';

import 'package:sudoku_engine/sudoku_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

void main() {
  const rater = Rater();

  group('solvableWithSingles', () {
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

    test('tabuleiros inválidos dão false (MG-03)', () {
      final swapped = List<int>.of(classicSolution);
      final t = swapped[0];
      swapped
        ..[0] = swapped[1]
        ..[1] = t;
      final conflict = List<int>.of(classicPuzzle)..[2] = 5; // dois 5 na linha
      for (final bad in [List<int>.filled(81, 5), swapped, conflict]) {
        expect(rater.solvableWithSingles(bad), isFalse);
        expect(rater.rate(bad).isSolved, isFalse);
        expect(rater.rate(bad).score, Rating.unsolvedScore);
      }
    });

    test('não altera a lista recebida', () {
      final grid = List<int>.of(classicPuzzle);
      rater.rate(grid);
      expect(grid, classicPuzzle);
    });
  });

  group('rate', () {
    test('nota é a da técnica mais difícil usada', () {
      final r = rater.rate(classicPuzzle);
      expect(r.isSolved, isTrue);
      expect(r.score, r.hardest!.score);
      expect(r.hardest!.index, lessThanOrEqualTo(Technique.nakedSingle.index));
      expect(r.steps.values.fold(0, (a, b) => a + b), greaterThanOrEqualTo(51));
    });

    test('tabuleiro completo: nota 0, nenhuma técnica', () {
      final r = rater.rate(classicSolution);
      expect(r.isSolved, isTrue);
      expect(r.score, 0);
      expect(r.hardest, isNull);
    });

    test('upTo limita as técnicas', () {
      final full = rater.rate(needsMoreThanSingles);
      expect(full.isSolved, isTrue);
      final limited = rater.rate(
        needsMoreThanSingles,
        upTo: Technique.claiming,
      );
      expect(
        limited.hardest!.index,
        lessThanOrEqualTo(Technique.claiming.index),
      );
    });

    test('as técnicas estão em ordem crescente de nota', () {
      for (var i = 1; i < Technique.values.length; i++) {
        expect(
          Technique.values[i].score,
          greaterThanOrEqualTo(Technique.values[i - 1].score),
        );
      }
    });

    test('nenhuma técnica elimina o valor certo, em 400 puzzles difíceis', () {
      // Puzzles com poucas pistas e sem limite de nota: exercitam todas
      // as técnicas, inclusive a contradição.
      final profile = GenerationProfile(minClues: 22, maxClues: 26);
      const gen = Generator();
      final used = <Technique>{};
      for (var seed = 0; seed < 400; seed++) {
        final p = gen.generate(profile, random: Random(seed));
        final r = rater.rateChecked(p.givens, p.solution);
        used.addAll(r.steps.keys);
      }
      // Toda técnica disparou pelo menos uma vez: o teste cobre cada uma.
      expect(used, containsAll(Technique.values));
    }, timeout: const Timeout(Duration(minutes: 2)));
  });
}
