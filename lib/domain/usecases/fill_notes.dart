import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/cell.dart';
import 'package:sudoku/domain/entities/game_session.dart';

/// Preenche as anotações de todas as células vazias com os números que ainda
/// não aparecem na mesma linha, coluna ou bloco.
///
/// Substitui as anotações que já existirem. É uma jogada só: um desfazer traz
/// tudo de volta. Olha os números do tabuleiro, inclusive os errados, e nunca
/// a solução.
class FillNotes {
  const new();

  GameSession call(GameSession session) {
    if (session.isPaused || session.isCompleted) return session;
    final board = session.board;
    final next = Board([
      for (var i = 0; i < Board.cellCount; i++)
        if (board[i].isEmpty) _candidates(board, i) else board[i],
    ]);
    return next == board ? session : session.applyMove(next);
  }

  static Cell _candidates(Board board, int index) {
    var notes = 0x1FF;
    for (final p in Board.peersOf(index)) {
      final v = board[p].value;
      if (v != 0) notes &= ~(1 << (v - 1));
    }
    return Cell(notes: notes);
  }
}
