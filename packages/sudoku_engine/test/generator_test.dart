import 'dart:math';

import 'package:sudoku_engine/sudoku_engine.dart';
import 'package:test/test.dart';

/// Mesmas faixas que o app usa para os quatro níveis (lib/domain/entities/
/// difficulty.dart). As faixas de nota não se sobrepõem.
final profiles = <String, GenerationProfile>{
  'Fácil': GenerationProfile(minClues: 36, maxClues: 40, maxScore: 1.5),
  'Médio': GenerationProfile(
    minClues: 30,
    maxClues: 35,
    minScore: 2.3,
    maxScore: 2.8,
    minSteps: 2,
    stepsFrom: 2.3,
  ),
  'Difícil': GenerationProfile(
    minClues: 26,
    maxClues: 31,
    minScore: 3,
    maxScore: 4.1,
    minSteps: 3,
    stepsFrom: 2.6,
  ),
  'Especialista': GenerationProfile(
    minClues: 22,
    maxClues: 27,
    minScore: 4.2,
    maxScore: 6,
  ),
};

void main() {
  const generator = Generator();
  const solver = Solver();
  const rater = Rater();
  const seeds = 40;

  for (final MapEntry(key: name, value: profile) in profiles.entries) {
    group('Generator · $name', () {
      test(
        'gera $seeds puzzles válidos, únicos, na faixa de pistas e nota',
        () {
          for (var seed = 0; seed < seeds; seed++) {
            final puzzle = generator.generate(profile, random: Random(seed));
            final reason = '$name, semente $seed';

            expect(
              puzzle.clueCount,
              inInclusiveRange(profile.minClues, profile.maxClues),
              reason: reason,
            );
            expect(Validator.isSolved(puzzle.solution), isTrue, reason: reason);
            expect(
              Validator.matchesSolution(puzzle.givens, puzzle.solution),
              isTrue,
              reason: reason,
            );
            expect(solver.countSolutions(puzzle.givens), 1, reason: reason);
            final rating = rater.rate(puzzle.givens);
            expect(rating.isSolved, isTrue, reason: reason);
            expect(profile.accepts(rating), isTrue, reason: reason);
            expect(
              rating.steps,
              isNot(contains(Technique.contradiction)),
              reason: reason,
            );
            expect(puzzle.rating!.score, rating.score, reason: reason);
          }
        },
      );

      test('raramente precisa de muitas tentativas', () {
        // Teto determinístico no lugar de um limite de tempo (MG-08). Em
        // 1000 sementes, o pior caso medido foi 118 tentativas (Médio, pelo
        // mínimo de passos); o gerador usa 200 por padrão.
        for (var seed = 100; seed < 100 + seeds; seed++) {
          expect(
            () => generator.generate(
              profile,
              random: Random(seed),
              maxAttempts: 150,
            ),
            returnsNormally,
            reason: '$name, semente $seed',
          );
        }
      });
    });
  }

  test('os níveis não se sobrepõem em nota', () {
    final list = profiles.values.toList();
    for (var i = 1; i < list.length; i++) {
      expect(list[i].minScore, greaterThan(list[i - 1].maxScore));
    }
  });

  test('a mesma semente gera o mesmo puzzle', () {
    final profile = profiles['Médio']!;
    final a = generator.generate(profile, random: Random(7));
    final b = generator.generate(profile, random: Random(7));
    expect(a.givens, b.givens);
    expect(a.solution, b.solution);
  });

  test('sementes diferentes geram puzzles diferentes', () {
    final profile = profiles['Médio']!;
    final a = generator.generate(profile, random: Random(1));
    final b = generator.generate(profile, random: Random(2));
    expect(a.givens, isNot(equals(b.givens)));
  });

  test('lança GenerationException quando o perfil é inalcançável', () {
    // 17 pistas exatas por remoção aleatória é praticamente impossível.
    final impossible = GenerationProfile(minClues: 17, maxClues: 17);
    expect(
      () => generator.generate(impossible, random: Random(0), maxAttempts: 3),
      throwsA(isA<GenerationException>()),
    );
  });

  group('validação em tempo de execução (MG-06)', () {
    test('perfil com faixas impossíveis', () {
      expect(
        () => GenerationProfile(minClues: 40, maxClues: 30),
        throwsArgumentError,
      );
      expect(
        () => GenerationProfile(minClues: 16, maxClues: 30),
        throwsArgumentError,
      );
      expect(
        () => GenerationProfile(
          minClues: 30,
          maxClues: 32,
          minScore: 3,
          maxScore: 2,
        ),
        throwsArgumentError,
      );
    });

    test('maxAttempts menor que 1', () {
      expect(
        () => generator.generate(profiles['Fácil']!, maxAttempts: 0),
        throwsArgumentError,
      );
    });

    test('Puzzle confere formato e pistas contra a solução', () {
      final puzzle = generator.generate(profiles['Fácil']!, random: Random(3));
      expect(() => puzzle.givens[0] = 1, throwsUnsupportedError);
      expect(
        () => Puzzle(givens: const [1], solution: puzzle.solution),
        throwsArgumentError,
      );
      final i = puzzle.givens.indexWhere((v) => v != 0);
      final wrong = List<int>.of(puzzle.givens)
        ..[i] = puzzle.solution[i] % 9 + 1;
      expect(
        () => Puzzle(givens: wrong, solution: puzzle.solution),
        throwsArgumentError,
      );
      expect(
        () => Puzzle(givens: puzzle.givens, solution: List<int>.filled(81, 0)),
        throwsArgumentError,
      );
    });
  });

  test('GenerationProfile compara por valor', () {
    expect(
      GenerationProfile(minClues: 30, maxClues: 32, minScore: 1),
      GenerationProfile(minClues: 30, maxClues: 32, minScore: 1),
    );
  });

  group('shuffleGrid', () {
    test('mantém a grade válida', () {
      final rng = Random(5);
      final grid = solver.solve(List<int>.filled(81, 0), random: rng)!;
      for (var k = 0; k < 50; k++) {
        final shuffled = Generator.shuffleGrid(grid, rng);
        expect(Validator.isSolved(shuffled), isTrue);
      }
    });

    test('tira o viés de posição do solver (MG-04)', () {
      // Banda "pura": a mini-linha de cima do 1º bloco da banda tem o mesmo
      // conjunto que uma mini-linha do 2º bloco. Sem o embaralhamento a
      // banda 0 sai pura ~10% das vezes e as outras ~5,5%.
      final rng = Random(11);
      final pure = List<int>.filled(3, 0);
      const n = 4000;
      for (var k = 0; k < n; k++) {
        final g = Generator.shuffleGrid(
          solver.solve(List<int>.filled(81, 0), random: rng)!,
          rng,
        );
        for (var band = 0; band < 3; band++) {
          final top = {for (var c = 0; c < 3; c++) g[band * 27 + c]};
          final isPure = [0, 1, 2].any(
            (r) =>
                {for (var c = 3; c < 6; c++) g[band * 27 + r * 9 + c]}
                    .containsAll(top),
          );
          if (isPure) pure[band]++;
        }
      }
      final rates = [for (final p in pure) p / n];
      // Sem viés, as três bandas ficam próximas (tolerância de ~4 erros
      // padrão para n = 4000).
      final spread = rates.reduce(max) - rates.reduce(min);
      expect(spread, lessThan(0.025), reason: '$rates');
    });
  });
}
