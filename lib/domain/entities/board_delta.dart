import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/cell.dart';

/// Uma célula que mudou numa jogada: como era e como ficou.
@immutable
final class CellChange {
  const new(this.index, this.before, this.after);

  final int index;
  final Cell before;
  final Cell after;

  @override
  bool operator ==(Object other) =>
      other is CellChange &&
      other.index == index &&
      other.before == before &&
      other.after == after;

  @override
  int get hashCode => Object.hash(index, before, after);
}

/// Diferença entre dois tabuleiros: só as células que mudaram.
///
/// É o que o histórico de desfazer e refazer guarda. Uma jogada muda uma
/// célula e, às vezes, os rascunhos dos vizinhos, então o passo ocupa muito
/// menos que um tabuleiro inteiro.
@immutable
final class BoardDelta {
  new(List<CellChange> changes) : changes = List.unmodifiable(changes);

  /// O que muda de [from] para [to].
  factory between(Board from, Board to) => BoardDelta([
    for (var i = 0; i < from.cells.length; i++)
      if (from[i] != to[i]) CellChange(i, from[i], to[i]),
  ]);

  final List<CellChange> changes;

  /// Refaz a jogada sobre [board].
  Board apply(Board board) {
    final cells = List<Cell>.of(board.cells);
    for (final c in changes) {
      cells[c.index] = c.after;
    }
    return Board(cells, variant: board.variant);
  }

  /// Desfaz a jogada sobre [board].
  Board revert(Board board) {
    final cells = List<Cell>.of(board.cells);
    for (final c in changes) {
      cells[c.index] = c.before;
    }
    return Board(cells, variant: board.variant);
  }

  @override
  bool operator ==(Object other) {
    if (other is! BoardDelta || other.changes.length != changes.length) {
      return false;
    }
    for (var i = 0; i < changes.length; i++) {
      if (other.changes[i] != changes[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(changes);
}
