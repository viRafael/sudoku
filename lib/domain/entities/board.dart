import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/cell.dart';

/// Tabuleiro 9×9 imutável: 81 células, linha a linha.
@immutable
final class Board {
  new(List<Cell> cells) : cells = List<Cell>.unmodifiable(cells) {
    if (this.cells.length != cellCount) {
      throw ArgumentError.value(cells.length, 'cells', 'precisa ter 81');
    }
  }

  /// Tabuleiro inicial a partir das pistas (0 = vazia).
  factory fromGivens(List<int> givens) => Board([
    for (final v in givens)
      if (v == 0) Cell.empty else Cell.given(v),
  ]);

  static const int cellCount = 81;

  final List<Cell> cells;

  Cell operator [](int index) => cells[index];

  /// Valores das 81 células (0 = vazia).
  List<int> get values => [for (final c in cells) c.value];

  /// Novo tabuleiro com [cell] no lugar de [index].
  Board replace(int index, Cell cell) {
    final next = List<Cell>.of(cells);
    next[index] = cell;
    return Board(next);
  }

  /// Novo tabuleiro com [value] na célula [index] e esse número removido do
  /// rascunho das células da mesma linha, coluna e bloco (JE-01). O
  /// rascunho da própria célula some, como em qualquer número definitivo.
  Board placeAndClearPeerNotes(int index, int value) {
    final next = List<Cell>.of(cells);
    next[index] = cells[index].withValue(value);
    for (final peer in peersOf(index)) {
      final c = next[peer];
      if (c.isEmpty && c.hasNote(value)) next[peer] = c.toggleNote(value);
    }
    return Board(next);
  }

  /// As 20 células que dividem linha, coluna ou bloco com [index].
  static List<int> peersOf(int index) => _peers[index];

  static final List<List<int>> _peers = List.unmodifiable([
    for (var i = 0; i < cellCount; i++)
      List<int>.unmodifiable([
        for (var j = 0; j < cellCount; j++)
          if (j != i && sharesUnit(i, j)) j,
      ]),
  ]);

  /// Células com número igual ao de outra célula da mesma linha, coluna ou
  /// bloco. Compara só o que está no tabuleiro, nunca a solução.
  Set<int> get conflicts => {
    for (var i = 0; i < cellCount; i++)
      if (!cells[i].isEmpty &&
          peersOf(i).any((p) => cells[p].value == cells[i].value))
        i,
  };

  static int rowOf(int index) => index ~/ 9;

  static int colOf(int index) => index % 9;

  static int boxOf(int index) => (index ~/ 27) * 3 + (index % 9) ~/ 3;

  /// Indica se [a] e [b] estão na mesma linha, coluna ou bloco.
  static bool sharesUnit(int a, int b) =>
      rowOf(a) == rowOf(b) || colOf(a) == colOf(b) || boxOf(a) == boxOf(b);

  @override
  bool operator ==(Object other) {
    if (other is! Board) return false;
    for (var i = 0; i < cellCount; i++) {
      if (other.cells[i] != cells[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(cells);
}
