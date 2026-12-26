import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/services/engine_technique_finder.dart';
import 'package:sudoku_engine/sudoku_engine.dart';

import '../support/fakes.dart';

void main() {
  test('toda técnica do motor tem uma no domínio', () {
    for (final t in Technique.values) {
      expect(EngineTechniqueFinder.techniqueFor(t).name, t.name);
    }
  });

  test('aponta uma célula vazia; tabuleiro completo não tem passo', () {
    final clue = const EngineTechniqueFinder().next(puzzleGivens)!;
    expect(puzzleGivens[clue.cell], 0);
    expect(clue.unit, inInclusiveRange(0, 26));
    expect(const EngineTechniqueFinder().next(puzzleSolution), isNull);
  });
}
