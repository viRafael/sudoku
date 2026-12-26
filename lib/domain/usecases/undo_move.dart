import 'package:sudoku/domain/entities/game_session.dart';

/// Volta ao tabuleiro anterior, sem limite.
class UndoMove {
  const new();

  GameSession call(GameSession session) {
    if (!session.canUndo || session.isPaused || session.isCompleted) {
      return session;
    }
    final undo = session.undoStack;
    return session.copyWith(
      board: undo.last.revert(session.board),
      undoStack: undo.sublist(0, undo.length - 1),
      redoStack: [...session.redoStack, undo.last],
    );
  }
}
