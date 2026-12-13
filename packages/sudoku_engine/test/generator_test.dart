import 'dart:math';

import 'package:sudoku_engine/sudoku_engine.dart';
import 'package:test/test.dart';

/// Mesmas faixas que o app usa para os quatro níveis (ver lib/domain).
const profiles = <String, GenerationProfile>{
  'Fácil': GenerationProfile(
    minClues: 36,
    maxClues: 40,
    techniques: TechniqueRequirement.singlesOnly,
  ),
  'Médio': GenerationProfile(
    minClues: 32,
    maxClues: 35,
    techniques: TechniqueRequirement.singlesOnly,
  ),
  'Difícil': GenerationProfile(minClues: 28, maxClues: 31),
  'Especialista': GenerationProfile(
    minClues: 22,
    maxClues: 27,
    techniques: TechniqueRequirement.beyondSingles,
  ),
};

void main() {
  const generator = Generator();
  const solver = Solver();
  const rater = Rater();
  const seeds = 25;

  for (final MapEntry(key: name, value: profile) in profiles.entries) {
    group('Generator · $name', () {
      test('gera $seeds puzzles válidos, únicos e dentro da faixa', () {
        final watch = Stopwatch()..start();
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
          expect(solver.solve(puzzle.givens), puzzle.solution, reason: reason);
          switch (profile.techniques) {
            case TechniqueRequirement.singlesOnly:
              expect(
                rater.solvableWithSingles(puzzle.givens),
                isTrue,
                reason: reason,
              );
            case TechniqueRequirement.beyondSingles:
              expect(
                rater.solvableWithSingles(puzzle.givens),
                isFalse,
                reason: reason,
              );
            case TechniqueRequirement.any:
              break;
          }
        }
        watch.stop();
        final avgMs = watch.elapsedMilliseconds / seeds;
        // Medição informativa; a meta de 1 s (RNF05) vale para o aparelho.
        printOnFailure('$name: média de ${avgMs.toStringAsFixed(1)} ms');
        expect(avgMs, lessThan(1000), reason: 'geração lenta demais');
      });
    });
  }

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
    const impossible = GenerationProfile(minClues: 17, maxClues: 17);
    expect(
      () => generator.generate(impossible, random: Random(0), maxAttempts: 3),
      throwsA(isA<GenerationException>()),
    );
  });

  test('Puzzle é imutável e valida o formato', () {
    final puzzle = generator.generate(profiles['Fácil']!, random: Random(3));
    expect(() => puzzle.givens[0] = 1, throwsUnsupportedError);
    expect(
      () => Puzzle(givens: const [1], solution: puzzle.solution),
      throwsArgumentError,
    );
  });

  test('GenerationProfile compara por valor', () {
    expect(
      const GenerationProfile(minClues: 30, maxClues: 32),
      const GenerationProfile(minClues: 30, maxClues: 32),
    );
  });
}
