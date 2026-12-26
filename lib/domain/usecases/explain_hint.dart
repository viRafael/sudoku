import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint_clue.dart';
import 'package:sudoku/domain/services/technique_finder.dart';

/// Primeiro passo da dica em dois passos: diz a técnica e onde olhar, sem
/// mudar a partida nem contar como dica usada.
///
/// Um número errado vem antes de tudo, porque impede qualquer dedução. Devolve
/// `null` se não há o que explicar; aí a dica revela o valor direto.
class ExplainHint {
  const new(this._finder);

  final TechniqueFinder _finder;

  HintClue? call(GameSession session) {
    if (session.isPaused || session.isCompleted) return null;
    for (var i = 0; i < Board.cellCount; i++) {
      if (session.isMistakeAt(i)) {
        return HintClue(
          technique: HintTechnique.mistake,
          unit: 18 + Board.boxOf(i),
          cell: i,
        );
      }
    }
    return _finder.next(session.board.values);
  }
}
