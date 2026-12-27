import 'dart:math';
import 'dart:typed_data';

import 'package:sudoku_engine/src/grid.dart';
import 'package:sudoku_engine/src/stable_random.dart';

/// Solucionador por backtracking com máscaras de bits.
///
/// Cada linha, coluna e bloco guarda uma máscara de 9 bits com os números já
/// usados. A busca escolhe sempre a célula vazia com menos candidatos
/// (heurística MRV), o que mantém a árvore pequena.
class Solver {
  /// Cria um solucionador sem estado.
  const new();

  /// Resolve [cells] e devolve o tabuleiro completo, ou `null` se não houver
  /// solução.
  ///
  /// Com [random], a ordem de tentativa dos números é embaralhada; o gerador
  /// usa isso para criar soluções completas variadas a partir de um tabuleiro
  /// vazio.
  List<int>? solve(List<int> cells, {Random? random}) {
    checkShape(cells);
    final search = _Search(cells, random);
    if (!search.init()) return null;
    if (!search.solveOne()) return null;
    return List<int>.unmodifiable(search.grid);
  }

  /// Conta as soluções de [cells], parando ao atingir [limit].
  ///
  /// Com o limite padrão de 2, o resultado diz se o puzzle não tem solução
  /// (0), tem solução única (1) ou tem mais de uma (2).
  int countSolutions(List<int> cells, {int limit = 2}) {
    checkShape(cells);
    if (limit < 1) {
      throw ArgumentError.value(limit, 'limit', 'deve ser pelo menos 1');
    }
    final search = _Search(cells, null);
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
    checkShape(cells);
    final search = _Search(cells, null)..stepsLeft = maxSteps;
    if (!search.init()) return 0;
    final found = search.count(limit, 0);
    return search.stepsLeft < 0 ? null : found;
  }

  /// Indica se [cells] tem exatamente uma solução.
  bool hasUniqueSolution(List<int> cells) => countSolutions(cells) == 1;
}

final class _Search {
  new(List<int> cells, this.random) : grid = Uint8List.fromList(cells);

  final Uint8List grid;
  final Random? random;
  final Uint16List rows = Uint16List(size);
  final Uint16List cols = Uint16List(size);
  final Uint16List boxes = Uint16List(size);

  /// Preenche as máscaras. Devolve `false` se as pistas já se contradizem.
  bool init() {
    for (var i = 0; i < cellCount; i++) {
      final v = grid[i];
      if (v == 0) continue;
      final bit = bitOf(v);
      final r = rowOf[i];
      final c = colOf[i];
      final b = boxOf[i];
      if ((rows[r] | cols[c] | boxes[b]) & bit != 0) return false;
      rows[r] |= bit;
      cols[c] |= bit;
      boxes[b] |= bit;
    }
    return true;
  }

  int _candidates(int i) =>
      ~(rows[rowOf[i]] | cols[colOf[i]] | boxes[boxOf[i]]) & allCandidates;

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
  }

  void _clear(int i, int v) {
    final mask = ~bitOf(v);
    grid[i] = 0;
    rows[rowOf[i]] &= mask;
    cols[colOf[i]] &= mask;
    boxes[boxOf[i]] &= mask;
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
