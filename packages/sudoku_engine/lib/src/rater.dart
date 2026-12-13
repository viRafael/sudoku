import 'dart:typed_data';

import 'package:sudoku_engine/src/grid.dart';

/// Avalia que técnicas um puzzle exige.
///
/// Hoje só reconhece as duas técnicas mais simples: *naked single* (a célula
/// só tem um candidato) e *hidden single* (o número só cabe em uma célula da
/// unidade). Isso basta para garantir que os níveis Fácil e Médio se resolvem
/// sem tentativa e erro.
class Rater {
  /// Cria um avaliador sem estado.
  const new();

  /// Indica se [cells] pode ser resolvido apenas com singles.
  bool solvableWithSingles(List<int> cells) {
    checkShape(cells);
    final grid = Uint8List.fromList(cells);
    final cand = Uint16List(cellCount);

    void recompute() {
      final rows = Uint16List(size);
      final cols = Uint16List(size);
      final boxes = Uint16List(size);
      for (var i = 0; i < cellCount; i++) {
        final v = grid[i];
        if (v == 0) continue;
        final bit = bitOf(v);
        rows[rowOf[i]] |= bit;
        cols[colOf[i]] |= bit;
        boxes[boxOf[i]] |= bit;
      }
      for (var i = 0; i < cellCount; i++) {
        cand[i] = grid[i] != 0
            ? 0
            : ~(rows[rowOf[i]] | cols[colOf[i]] | boxes[boxOf[i]]) &
                  allCandidates;
      }
    }

    var progress = true;
    while (progress) {
      progress = false;
      recompute();
      // Naked singles.
      for (var i = 0; i < cellCount; i++) {
        if (grid[i] != 0) continue;
        final mask = cand[i];
        if (mask == 0) return false;
        if (bitCount[mask] == 1) {
          // Um número por vez: os candidatos são recalculados antes do
          // próximo, então nunca dois singles conflitantes entram juntos.
          grid[i] = lowestValue(mask);
          progress = true;
          break;
        }
      }
      if (progress) continue;
      // Hidden singles.
      for (final unit in units) {
        for (var v = 1; v <= size && !progress; v++) {
          final bit = bitOf(v);
          var where = -1;
          var hits = 0;
          for (final i in unit) {
            if (grid[i] == v) {
              hits = -1;
              break;
            }
            if (cand[i] & bit != 0) {
              where = i;
              hits++;
            }
          }
          if (hits == 1) {
            grid[where] = v;
            progress = true;
          }
        }
        if (progress) break;
      }
    }
    return !grid.contains(0);
  }
}
