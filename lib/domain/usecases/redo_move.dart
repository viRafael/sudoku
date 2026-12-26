import 'package:sudoku/domain/entities/game_session.dart';

/// Refaz a última jogada desfeita.
class RedoMove {
  const new();

  GameSession call(GameSession session) {
    if (!session.canRedo || session.isPaused || session.isCompleted) {
      return session;
    }
    final redo = session.redoStack;
    return session.copyWith(
      board: redo.last.apply(session.board),
      redoStack: redo.sublist(0, redo.length - 1),
      undoStack: [...session.undoStack, redo.last],
    );
  }
}
