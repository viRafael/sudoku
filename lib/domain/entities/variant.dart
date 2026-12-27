/// Regras do tabuleiro.
///
/// Os nomes vão para o arquivo da partida: não podem mudar.
enum Variant {
  /// 9×9, com blocos 3×3.
  classic(size: 9, boxRows: 3, boxCols: 3),

  /// 6×6, com blocos de 2 linhas por 3 colunas.
  mini(size: 6, boxRows: 2, boxCols: 3),

  /// O clássico em que as duas diagonais também não repetem números.
  diagonal(size: 9, boxRows: 3, boxCols: 3, diagonals: true);

  new({
    required this.size,
    required this.boxRows,
    required this.boxCols,
    this.diagonals = false,
  });

  /// Lado do tabuleiro, e também o maior número.
  final int size;

  /// Linhas de um bloco.
  final int boxRows;

  /// Colunas de um bloco.
  final int boxCols;

  /// As duas diagonais também não repetem números.
  final bool diagonals;

  int get cellCount => size * size;

  int rowOf(int index) => index ~/ size;

  int colOf(int index) => index % size;

  /// Blocos na ordem de leitura.
  int boxOf(int index) =>
      rowOf(index) ~/ boxRows * (size ~/ boxCols) + colOf(index) ~/ boxCols;

  /// A diagonal [d] (0 desce para a direita, 1 sobe) passa por [index].
  bool isOnDiagonal(int d, int index) =>
      diagonals &&
      (d == 0
          ? rowOf(index) == colOf(index)
          : rowOf(index) + colOf(index) == size - 1);

  bool isOnAnyDiagonal(int index) =>
      isOnDiagonal(0, index) || isOnDiagonal(1, index);

  /// Indica se [a] e [b] dividem linha, coluna, bloco ou diagonal.
  bool sharesUnit(int a, int b) =>
      rowOf(a) == rowOf(b) ||
      colOf(a) == colOf(b) ||
      boxOf(a) == boxOf(b) ||
      (isOnDiagonal(0, a) && isOnDiagonal(0, b)) ||
      (isOnDiagonal(1, a) && isOnDiagonal(1, b));

  /// As outras células que dividem uma unidade com [index]: 20 no clássico.
  List<int> peersOf(int index) => _peers[this.index][index];

  /// Linhas, colunas, blocos e, se valerem, diagonais, nesta ordem.
  List<List<int>> get units => _units[index];

  static final List<List<List<int>>> _peers = [
    for (final v in values)
      List.unmodifiable([
        for (var i = 0; i < v.cellCount; i++)
          List<int>.unmodifiable([
            for (var j = 0; j < v.cellCount; j++)
              if (j != i && v.sharesUnit(i, j)) j,
          ]),
      ]),
  ];

  static final List<List<List<int>>> _units = [
    for (final v in values)
      List.unmodifiable([
        for (final of in [v.rowOf, v.colOf, v.boxOf])
          for (var n = 0; n < v.size; n++)
            List<int>.unmodifiable([
              for (var i = 0; i < v.cellCount; i++)
                if (of(i) == n) i,
            ]),
        if (v.diagonals)
          for (var d = 0; d < 2; d++)
            List<int>.unmodifiable([
              for (var i = 0; i < v.cellCount; i++)
                if (v.isOnDiagonal(d, i)) i,
            ]),
      ]),
  ];
}
