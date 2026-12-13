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

  test('perfis espelham os níveis', () {
    final p = EnginePuzzleGenerator.profileFor(Difficulty.expert);
    expect(p.minClues, 22);
    expect(p.maxClues, 27);
    expect(p.techniques, engine.TechniqueRequirement.beyondSingles);
    expect(
      EnginePuzzleGenerator.profileFor(Difficulty.hard).techniques,
      engine.TechniqueRequirement.any,
    );
    expect(
      EnginePuzzleGenerator.profileFor(Difficulty.easy).techniques,
      engine.TechniqueRequirement.singlesOnly,
    );
  });
}
