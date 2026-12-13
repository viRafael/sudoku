import 'package:sudoku/domain/entities/game_session.dart';

/// Insere um número definitivo (modo caneta).
///
/// Sobrescreve o rascunho da célula. Se o número for diferente da solução,
/// conta um erro, sem limite. Pistas, partidas pausadas ou concluídas e
/// células que já têm esse número não mudam.
class PlaceNumber {
  const new();

  GameSession call(GameSession session, int index, int value) {
    RangeError.checkValueInInterval(value, 1, 9, 'value');
    if (session.isPaused || session.isCompleted) return session;
    final cell = session.board[index];
    if (cell.isGiven || cell.value == value) return session;
    final next = session.board.replace(index, cell.withValue(value));
    final isMistake = value != session.solution[index];
    return session.applyMove(next, mistakesAdded: isMistake ? 1 : 0);
  }
}
