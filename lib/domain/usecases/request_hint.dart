import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/game_session.dart';

/// Resultado de uma dica: a sessão nova e a célula revelada, ou `null` se
/// não havia o que revelar.
@immutable
final class HintResult {
  const new(this.session, this.index);

  final GameSession session;
  final int? index;
}

/// Revela o valor da solução como número definitivo, sem limite de uso.
///
/// Usa a célula `selected` se ela estiver vazia ou errada. Caso contrário
/// (nenhuma seleção, pista ou número já correto), revela a primeira célula
/// vazia ou errada na ordem de leitura. Dica não conta como erro e pode ser
/// desfeita.
class RequestHint {
  const new();

  HintResult call(GameSession session, {int? selected}) {
    if (session.isPaused || session.isCompleted) {
      return HintResult(session, null);
    }
    final index = (selected != null && _needsHelp(session, selected))
        ? selected
        : _firstNeedingHelp(session);
    if (index == null) return HintResult(session, null);
    final cell = session.board[index];
    final next = session.board.replace(
      index,
      cell.withValue(session.solution[index]),
    );
    return HintResult(session.applyMove(next), index);
  }

  static bool _needsHelp(GameSession s, int i) =>
      !s.board[i].isGiven && s.board[i].value != s.solution[i];

  static int? _firstNeedingHelp(GameSession s) {
    for (var i = 0; i < Board.cellCount; i++) {
      if (_needsHelp(s, i)) return i;
    }
    return null;
  }
}
