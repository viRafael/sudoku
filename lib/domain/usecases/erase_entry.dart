import 'package:sudoku/domain/entities/game_session.dart';

/// Borracha: apaga o número ou o rascunho de uma célula.
///
/// Pistas não são apagadas. Erros já contabilizados continuam contando.
class EraseEntry {
  const new();

  GameSession call(GameSession session, int index) {
    if (session.isPaused || session.isCompleted) return session;
    final cell = session.board[index];
    if (cell.isGiven || (cell.isEmpty && !cell.hasNotes)) return session;
    return session.applyMove(session.board.replace(index, cell.cleared()));
  }
}
