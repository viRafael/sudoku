import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/cell.dart';
import 'package:sudoku/domain/entities/variant.dart';

/// Tabuleiro imutável: as células de [variant], linha a linha. No clássico, 81.
@immutable
final class Board {
  new(List<Cell> cells, {this.variant = Variant.classic})
    : cells = List<Cell>.unmodifiable(cells) {
    if (this.cells.length != variant.cellCount) {
      throw ArgumentError.value(
        cells.length,
        'cells',
        'precisa ter ${variant.cellCount}',
      );
    }
  }

  /// Tabuleiro inicial a partir das pistas (0 = vazia).
  factory fromGivens(List<int> givens, {Variant variant = Variant.classic}) =>
      Board([
        for (final v in givens)
          if (v == 0) Cell.empty else Cell.given(v),
      ], variant: variant);

  final Variant variant;

  final List<Cell> cells;

  Cell operator [](int index) => cells[index];

  /// Valores das células (0 = vazia).
  List<int> get values => [for (final c in cells) c.value];

  /// Novo tabuleiro com [cell] no lugar de [index].
  Board replace(int index, Cell cell) {
    final next = List<Cell>.of(cells);
    next[index] = cell;
    return Board(next, variant: variant);
  }

  /// Novo tabuleiro com [value] na célula [index] e esse número removido do
  /// rascunho das células da mesma linha, coluna e bloco (JE-01). O
  /// rascunho da própria célula some, como em qualquer número definitivo.
  Board placeAndClearPeerNotes(int index, int value) {
    final next = List<Cell>.of(cells);
    next[index] = cells[index].withValue(value);
    for (final peer in variant.peersOf(index)) {
      final c = next[peer];
      if (c.isEmpty && c.hasNote(value)) next[peer] = c.toggleNote(value);
    }
    return Board(next, variant: variant);
  }

  /// Células com número igual ao de outra célula da mesma linha, coluna,
  /// bloco ou diagonal. Compara só o que está no tabuleiro, nunca a solução.
  Set<int> get conflicts => {
    for (var i = 0; i < cells.length; i++)
      if (!cells[i].isEmpty &&
          variant.peersOf(i).any((p) => cells[p].value == cells[i].value))
        i,
  };

  @override
  bool operator ==(Object other) {
    if (other is! Board || other.variant != variant) return false;
    for (var i = 0; i < cells.length; i++) {
      if (other.cells[i] != cells[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(cells);
}
