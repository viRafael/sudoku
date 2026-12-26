import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/services/engine_puzzle_generator.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku_engine/sudoku_engine.dart' as engine;

void main() {
  for (final d in Difficulty.values) {
    test(
      'gera ${d.name} num Isolate, dentro da faixa e com solução única',
      () async {
        final puzzle = await const EnginePuzzleGenerator().generate(d);
        final clues = puzzle.givens.where((v) => v != 0).length;
        expect(clues, inInclusiveRange(d.minClues, d.maxClues));
        final rating = const engine.Rater().rate(puzzle.givens);
        expect(rating.score, inInclusiveRange(d.minScore, d.maxScore));
        expect(rating.stepsFrom(d.stepsFrom), greaterThanOrEqualTo(d.minSteps));
        expect(const engine.Solver().countSolutions(puzzle.givens), 1);
        expect(engine.Validator.isSolved(puzzle.solution), isTrue);
        expect(
          engine.Validator.matchesSolution(puzzle.givens, puzzle.solution),
          isTrue,
        );
      },
    );
  }

  test('sem Isolate também funciona', () async {
    final puzzle = await const EnginePuzzleGenerator(useIsolate: false)
        .generate(Difficulty.easy);
    expect(puzzle.solution.length, 81);
  });

  group('nova tentativa automática', () {
    // Falha de verdade do motor: nenhum puzzle do nível sai com 81 pistas.
    Never exhaust() {
      const engine.Generator().generate(
        engine.GenerationProfile(minClues: 81, maxClues: 81, minScore: 5),
        maxAttempts: 1,
      );
      throw StateError('devia ter falhado');
    }

    test('tenta de novo até conseguir', () {
      var attempts = 0;
      final result = EnginePuzzleGenerator.retry(() {
        if (++attempts < 2000) exhaust();
        return 'puzzle';
      }, canContinue: () => true);
      expect((result, attempts), ('puzzle', 2000));
    });

    test('desiste depois de 10 rodadas de 200', () {
      var attempts = 0;
      expect(
        () => EnginePuzzleGenerator.retry<void>(() {
          attempts++;
          exhaust();
        }, canContinue: () => true),
        throwsA(isA<engine.GenerationException>()),
      );
      expect(attempts, 2000);
    });

    test('desiste quando o tempo acaba, mesmo sobrando tentativas', () {
      var attempts = 0;
      expect(
        () => EnginePuzzleGenerator.retry<void>(() {
          attempts++;
          exhaust();
        }, canContinue: () => attempts < 3),
        throwsA(isA<engine.GenerationException>()),
      );
      expect(attempts, 3);
    });

    test('o limite é de 10 s e vale com o motor de verdade', () {
      expect(EnginePuzzleGenerator.timeLimit, const Duration(seconds: 10));
      // Com 17 pistas, as 2000 tentativas levariam muito mais que o limite.
      final impossible = engine.GenerationProfile(
        minClues: 17,
        maxClues: 17,
        minScore: 6,
        maxScore: 6,
      );
      const limit = Duration(milliseconds: 200);
      final watch = Stopwatch()..start();
      expect(
        () => EnginePuzzleGenerator.generateWithin(limit, impossible, 1),
        throwsA(isA<engine.GenerationException>()),
      );
      expect(watch.elapsed, greaterThanOrEqualTo(limit));
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });

    test('outro erro não é repetido', () {
      var attempts = 0;
      expect(
        () => EnginePuzzleGenerator.retry<void>(() {
          attempts++;
          throw StateError('defeito');
        }, canContinue: () => true),
        throwsStateError,
      );
      expect(attempts, 1);
    });
  });

  test('perfis espelham os níveis e não se sobrepõem', () {
    final p = EnginePuzzleGenerator.profileFor(Difficulty.expert);
    expect(p.minClues, 22);
    expect(p.maxClues, 27);
    expect(p.minScore, 4.2);
    expect(p.maxScore, 6, reason: 'abaixo da contradição, que vale 7');
    final hard = EnginePuzzleGenerator.profileFor(Difficulty.hard);
    expect((hard.minSteps, hard.stepsFrom), (3, 2.6));
    for (var i = 1; i < Difficulty.values.length; i++) {
      expect(
        Difficulty.values[i].minScore,
        greaterThan(Difficulty.values[i - 1].maxScore),
      );
    }
  });
}
