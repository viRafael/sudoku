import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/board_delta.dart';
import 'package:sudoku/domain/entities/cell.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/domain/usecases/place_number.dart';

import '../support/fakes.dart';

void main() {
  test('partida nova e jogadas normais são coerentes', () {
    var s = newSession();
    expect(s.invariantViolation(), isNull);
    s = const PlaceNumber()(s, 2, 1);
    expect(s.invariantViolation(), isNull);
  });

  test('pista diferente da solução', () {
    final s = newSession();
    final solution = List<int>.of(s.solution);
    final other = solution.indexWhere((v) => v != solution[0]);
    solution
      ..[other] = solution[0]
      ..[0] = s.solution[other];
    final broken = GameSession(
      difficulty: s.difficulty,
      board: s.board,
      solution: solution,
    );
    expect(broken.invariantViolation(), isNotNull);
  });

  test('solução que não é uma grade válida', () {
    final s = newSession();
    final broken = GameSession(
      difficulty: s.difficulty,
      board: Board.fromGivens(List.filled(81, 0)),
      solution: List.filled(81, 1),
    );
    expect(broken.invariantViolation(), contains('solução'));
    expect(s.invariantViolation(), isNull);
  });

  test('histórico com pistas diferentes', () {
    final s = newSession();
    final odd = s.board.replace(0, const Cell(value: 5));
    final broken = s.copyWith(undoStack: [BoardDelta.between(odd, s.board)]);
    expect(broken.invariantViolation(), contains('pistas'));
  });

  test('histórico que não parte do tabuleiro atual', () {
    final s = newSession();
    BoardDelta step(Cell before, Cell after, {int index = 2}) =>
        BoardDelta([CellChange(index, before, after)]);
    const four = Cell(value: 4);
    // A casa 2 está vazia: não há um 4 para desfazer nem para trocar.
    expect(
      s.copyWith(undoStack: [step(Cell.empty, four)]).invariantViolation(),
      contains('não bate'),
    );
    expect(
      s.copyWith(redoStack: [step(four, Cell.empty)]).invariantViolation(),
      contains('não bate'),
    );
    expect(
      s
          .copyWith(redoStack: [step(Cell.empty, four, index: 81)])
          .invariantViolation(),
      contains('fora'),
    );
    expect(
      s
          .copyWith(
            redoStack: [step(Cell.empty, const Cell(value: 4, notes: 1))],
          )
          .invariantViolation(),
      contains('rascunho'),
    );
  });

  test('número com rascunho', () {
    final s = newSession();
    final odd = s.board.replace(2, const Cell(value: 4, notes: 1));
    expect(s.copyWith(board: odd).invariantViolation(), contains('rascunho'));
  });

  test('vizinhos: 20 células, sem a própria', () {
    for (final i in [0, 40, 80]) {
      final peers = Variant.classic.peersOf(i);
      expect(peers.length, 20);
      expect(peers, isNot(contains(i)));
      expect(peers.every((p) => Variant.classic.sharesUnit(p, i)), isTrue);
    }
  });
}
