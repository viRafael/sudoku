import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/services/technique_finder.dart';

/// Procura a dica a explicar, sem mudar a partida nem contar como dica usada.
///
/// Um número errado vem antes de tudo, porque impede qualquer dedução. Devolve
/// `null` se não há o que explicar.
class FindHint {
  const new(this._finder);

  final TechniqueFinder _finder;

  Hint? call(GameSession session) {
    if (session.isPaused || session.isCompleted) return null;
    for (var i = 0; i < Board.cellCount; i++) {
      if (session.isMistakeAt(i)) return MistakeHint(i);
    }
    return _finder.explain(session.board.values);
  }
}
