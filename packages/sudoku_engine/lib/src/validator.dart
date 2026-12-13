import 'package:sudoku_engine/src/grid.dart';

/// Verificações de regras sobre um tabuleiro.
abstract final class Validator {
  /// Indica se [cells] está completo e cada linha, coluna e bloco tem os
  /// números de 1 a 9 sem repetição.
  static bool isSolved(List<int> cells) {
    checkShape(cells);
    for (final unit in units) {
      var seen = 0;
      for (final i in unit) {
        final v = cells[i];
        if (v == 0) return false;
        seen |= bitOf(v);
      }
      if (seen != allCandidates) return false;
    }
    return true;
  }

  /// Indica se nenhuma linha, coluna ou bloco repete um número. Células
  /// vazias são ignoradas.
  static bool isConsistent(List<int> cells) {
    checkShape(cells);
    for (final unit in units) {
      var seen = 0;
      for (final i in unit) {
        final v = cells[i];
        if (v == 0) continue;
        final bit = bitOf(v);
        if (seen & bit != 0) return false;
        seen |= bit;
      }
    }
    return true;
  }

  /// Indica se [puzzle] é um subconjunto de [solution]: cada pista do puzzle
  /// tem o mesmo valor na solução.
  static bool matchesSolution(List<int> puzzle, List<int> solution) {
    checkShape(puzzle);
    checkShape(solution);
    for (var i = 0; i < cellCount; i++) {
      if (puzzle[i] != 0 && puzzle[i] != solution[i]) return false;
    }
    return true;
  }
}
