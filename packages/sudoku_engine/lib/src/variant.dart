import 'dart:typed_data';

import 'package:sudoku_engine/src/grid.dart' as classic;

/// Regras do tabuleiro.
enum Variant {
  /// 9×9, com blocos 3×3.
  classic(size: 9, boxRows: 3, boxCols: 3, minClues: 17),

  /// 6×6, com blocos de 2 linhas por 3 colunas.
  mini(size: 6, boxRows: 2, boxCols: 3, minClues: 8),

  /// O clássico em que as duas diagonais também não repetem números.
  diagonal(size: 9, boxRows: 3, boxCols: 3, minClues: 12, diagonals: true);

  new({
    required this.size,
    required this.boxRows,
    required this.boxCols,
    required this.minClues,
    this.diagonals = false,
  });

  /// Lado do tabuleiro, e também o maior número.
  final int size;

  /// Linhas de um bloco.
  final int boxRows;

  /// Colunas de um bloco.
  final int boxCols;

  /// Menor quantidade de pistas com solução única conhecida.
  final int minClues;

  /// As duas diagonais são unidades, como as linhas.
  final bool diagonals;

  /// Quantidade de células.
  int get cellCount => size * size;

  /// Tabelas pré-calculadas.
  Layout get layout => _layouts[index];

  static final List<Layout> _layouts = [for (final v in values) Layout._(v)];
}

/// Geometria de uma [Variant], pronta para consulta rápida.
final class Layout {
  new _(this.variant)
    : size = variant.size,
      cellCount = variant.cellCount,
      all = (1 << variant.size) - 1,
      rowOf = _table(variant, (r, c) => r),
      colOf = _table(variant, (r, c) => c),
      boxOf = _table(
        variant,
        (r, c) =>
            r ~/ variant.boxRows * (variant.size ~/ variant.boxCols) +
            c ~/ variant.boxCols,
      ),
      diagonalsOf = _table(
        variant,
        (r, c) => !variant.diagonals
            ? 0
            : (r == c ? 1 : 0) | (r + c == variant.size - 1 ? 2 : 0),
      );

  static Uint8List _table(Variant v, int Function(int row, int col) of) =>
      Uint8List.fromList([
        for (var r = 0; r < v.size; r++)
          for (var c = 0; c < v.size; c++) of(r, c),
      ]);

  /// Regras que esta geometria segue.
  final Variant variant;

  /// Lado do tabuleiro.
  final int size;

  /// Quantidade de células.
  final int cellCount;

  /// Máscara com todos os candidatos ligados.
  final int all;

  /// Linha de cada célula.
  final Uint8List rowOf;

  /// Coluna de cada célula.
  final Uint8List colOf;

  /// Bloco de cada célula, na ordem de leitura.
  final Uint8List boxOf;

  /// Diagonais que valem para cada célula: bit 0 é a que desce para a direita,
  /// e bit 1, a que sobe.
  final Uint8List diagonalsOf;

  /// Linhas, colunas, blocos e, se valerem, as duas diagonais, nesta ordem.
  late final List<List<int>> units = List.unmodifiable([
    for (final of in [rowOf, colOf, boxOf])
      for (var n = 0; n < size; n++)
        List<int>.unmodifiable([
          for (var i = 0; i < cellCount; i++)
            if (of[i] == n) i,
        ]),
    if (variant.diagonals)
      for (final bit in [1, 2])
        List<int>.unmodifiable([
          for (var i = 0; i < cellCount; i++)
            if (diagonalsOf[i] & bit != 0) i,
        ]),
  ]);

  /// Células que dividem alguma unidade com cada célula.
  late final List<Uint8List> peers = List.unmodifiable([
    for (var i = 0; i < cellCount; i++)
      Uint8List.fromList([
        for (var j = 0; j < cellCount; j++)
          if (sees(i, j)) j,
      ]),
  ]);

  /// [a] e [b] dividem alguma unidade.
  bool sees(int a, int b) =>
      a != b &&
      (rowOf[a] == rowOf[b] ||
          colOf[a] == colOf[b] ||
          boxOf[a] == boxOf[b] ||
          diagonalsOf[a] & diagonalsOf[b] != 0);

  /// Lança [ArgumentError] se [cells] não for um tabuleiro deste tamanho.
  void checkShape(List<int> cells) {
    if (variant == Variant.classic) return classic.checkShape(cells);
    if (cells.length != cellCount || cells.any((v) => v < 0 || v > size)) {
      throw ArgumentError.value(cells, 'cells', 'não serve para $variant');
    }
  }
}
