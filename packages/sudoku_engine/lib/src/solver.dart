import 'dart:math';
import 'dart:typed_data';

import 'package:sudoku_engine/src/grid.dart' show bitCount, bitOf, lowestValue;
import 'package:sudoku_engine/src/stable_random.dart';
import 'package:sudoku_engine/src/variant.dart';

/// Solucionador por backtracking com máscaras de bits.
///
/// Cada linha, coluna e bloco guarda uma máscara de 9 bits com os números já
/// usados. A busca escolhe sempre a célula vazia com menos candidatos
/// (heurística MRV), o que mantém a árvore pequena.
class Solver {
  /// Cria um solucionador sem estado, para tabuleiros de [variant].
  const new({this.variant = Variant.classic});

  /// Regras dos tabuleiros.
  final Variant variant;

  /// Resolve [cells] e devolve o tabuleiro completo, ou `null` se não houver
  /// solução.
  ///
  /// Com [random], a ordem de tentativa dos números é embaralhada; o gerador
  /// usa isso para criar soluções completas variadas a partir de um tabuleiro
  /// vazio.
  List<int>? solve(List<int> cells, {Random? random}) {
    variant.layout.checkShape(cells);
    final search = _Search(variant.layout, cells, random);
    if (!search.init()) return null;
    if (!search.solveOne()) return null;
    return List<int>.unmodifiable(search.grid);
  }

  /// Conta as soluções de [cells], parando ao atingir [limit].
  ///
  /// Com o limite padrão de 2, o resultado diz se o puzzle não tem solução
  /// (0), tem solução única (1) ou tem mais de uma (2).
  int countSolutions(List<int> cells, {int limit = 2}) {
    variant.layout.checkShape(cells);
    if (limit < 1) {
      throw ArgumentError.value(limit, 'limit', 'deve ser pelo menos 1');
    }
    final search = _Search(variant.layout, cells, null);
    if (!search.init()) return 0;
    return search.count(limit, 0);
  }

  /// Como [countSolutions], mas desiste depois de [maxSteps] passos da busca e
  /// devolve `null`: não deu para conferir.
  ///
  /// Serve para um tabuleiro que veio de fora. Alguns, montados de propósito ou
  /// por acaso, levariam muitos segundos.
  int? countSolutionsWithin(
    List<int> cells, {
    required int maxSteps,
    int limit = 2,
  }) {
    variant.layout.checkShape(cells);
    final search = _Search(variant.layout, cells, null)..stepsLeft = maxSteps;
    if (!search.init()) return 0;
    final found = search.count(limit, 0);
    return search.stepsLeft < 0 ? null : found;
  }

  /// Indica se [cells] tem exatamente uma solução.
  bool hasUniqueSolution(List<int> cells) => countSolutions(cells) == 1;
}

final class _Search {
  new(Layout g, List<int> cells, this.random)
    : grid = Uint8List.fromList(cells),
      size = g.size,
      cellCount = g.cellCount,
      allCandidates = g.all,
      rowOf = g.rowOf,
      colOf = g.colOf,
      boxOf = g.boxOf,
      diagonalsOf = g.diagonalsOf,
      rows = Uint16List(g.size),
      cols = Uint16List(g.size),
      boxes = Uint16List(g.size);

  final int size;
  final int cellCount;
  final int allCandidates;
  final Uint8List rowOf;
  final Uint8List colOf;
  final Uint8List boxOf;
  final Uint8List diagonalsOf;

  final Uint8List grid;
  final Random? random;
  final Uint16List rows;
  final Uint16List cols;
  final Uint16List boxes;

  /// Números usados em cada combinação de diagonais: nenhuma, a primeira, a
  /// segunda ou as duas. A posição 0 nunca muda.
  final Uint16List diagonals = Uint16List(4);

  void _toggleDiagonals(int d, int bit) {
    if (d == 0) return;
    if (d & 1 != 0) _first ^= bit;
    if (d & 2 != 0) _second ^= bit;
    diagonals[1] = _first;
    diagonals[2] = _second;
    diagonals[3] = _first | _second;
  }

  int _first = 0;
  int _second = 0;

  /// Preenche as máscaras. Devolve `false` se as pistas já se contradizem.
  bool init() {
    for (var i = 0; i < cellCount; i++) {
      final v = grid[i];
      if (v == 0) continue;
      final bit = bitOf(v);
      final r = rowOf[i];
      final c = colOf[i];
      final b = boxOf[i];
      final d = diagonalsOf[i];
      if ((rows[r] | cols[c] | boxes[b] | diagonals[d]) & bit != 0) {
        return false;
      }
      _toggleDiagonals(d, bit);
      rows[r] |= bit;
      cols[c] |= bit;
      boxes[b] |= bit;
    }
    return true;
  }

  int _candidates(int i) =>
      ~(rows[rowOf[i]] |
          cols[colOf[i]] |
          boxes[boxOf[i]] |
          diagonals[diagonalsOf[i]]) &
      allCandidates;

  /// Índice da célula vazia com menos candidatos; -1 se não há vazias e -2
  /// se alguma célula vazia ficou sem candidatos.
  int _pickCell() {
    var best = -1;
    var bestCount = 10;
    for (var i = 0; i < cellCount; i++) {
      if (grid[i] != 0) continue;
      final n = bitCount[_candidates(i)];
      if (n == 0) return -2;
      if (n < bestCount) {
        best = i;
        bestCount = n;
        if (n == 1) break;
      }
    }
    return best;
  }

  void _place(int i, int v) {
    final bit = bitOf(v);
    grid[i] = v;
    rows[rowOf[i]] |= bit;
    cols[colOf[i]] |= bit;
    boxes[boxOf[i]] |= bit;
    _toggleDiagonals(diagonalsOf[i], bit);
  }

  void _clear(int i, int v) {
    final mask = ~bitOf(v);
    grid[i] = 0;
    rows[rowOf[i]] &= mask;
    cols[colOf[i]] &= mask;
    boxes[boxOf[i]] &= mask;
    _toggleDiagonals(diagonalsOf[i], bitOf(v));
  }

  List<int> _valuesOf(int mask) {
    final values = <int>[
      for (var v = 1; v <= size; v++)
        if (mask & bitOf(v) != 0) v,
    ];
    final rng = random;
    if (rng != null) stableShuffle(values, rng);
    return values;
  }

  bool solveOne() {
    final i = _pickCell();
    if (i == -1) return true;
    if (i == -2) return false;
    for (final v in _valuesOf(_candidates(i))) {
      _place(i, v);
      if (solveOne()) return true;
      _clear(i, v);
    }
    return false;
  }

  /// Passos que [count] ainda pode dar. Negativo quando eles acabaram.
  int stepsLeft = 1 << 52;

  int count(int limit, int found) {
    if (--stepsLeft < 0) return found;
    final i = _pickCell();
    if (i == -1) return found + 1;
    if (i == -2) return found;
    var total = found;
    var mask = _candidates(i);
    while (mask != 0) {
      final v = lowestValue(mask);
      mask &= mask - 1;
      _place(i, v);
      total = count(limit, total);
      _clear(i, v);
      if (total >= limit || stepsLeft < 0) return total;
    }
    return total;
  }
}
