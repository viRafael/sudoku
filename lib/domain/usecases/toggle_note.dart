import 'package:sudoku/domain/entities/game_session.dart';

/// Liga ou desliga um candidato a lápis (modo rascunho).
///
/// Só vale para células vazias: uma célula com número definitivo ou uma
/// pista não recebe anotações.
class ToggleNote {
  const new();

  GameSession call(GameSession session, int index, int value) {
    RangeError.checkValueInInterval(value, 1, session.variant.size, 'value');
    if (session.isPaused || session.isCompleted) return session;
    final cell = session.board[index];
    if (cell.isGiven || !cell.isEmpty) return session;
    return session.applyMove(
      session.board.replace(index, cell.toggleNote(value)),
    );
  }
}
