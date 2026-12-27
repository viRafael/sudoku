import 'dart:math';

import 'package:sudoku_engine/src/diagonal_boards.dart';
import 'package:sudoku_engine/src/generator.dart';
import 'package:sudoku_engine/src/solver.dart';
import 'package:sudoku_engine/src/variant.dart';

/// Tabuleiros diagonais prontos, para os níveis em que gerar um na hora
/// demoraria num celular. Saem com os números trocados e virados.
abstract final class DiagonalStock {
  /// Níveis com lista: 'hard' e 'expert'.
  static bool has(String level) => diagonalBoards.containsKey(level);

  /// Um tabuleiro de [level]. Lança [ArgumentError] se ele não tiver lista.
  static Puzzle draw(String level, {Random? random}) {
    final boards = diagonalBoards[level];
    if (boards == null) throw ArgumentError.value(level, 'level', 'sem lista');
    final rng = random ?? Random();
    final givens = Generator.disguise(
      [
        for (final ch in boards[rng.nextInt(boards.length)].split(''))
          int.parse(ch),
      ],
      rng,
      variant: Variant.diagonal,
    );
    return Puzzle(
      givens: givens,
      solution: const Solver(variant: Variant.diagonal).solve(givens)!,
      variant: Variant.diagonal,
    );
  }
}
