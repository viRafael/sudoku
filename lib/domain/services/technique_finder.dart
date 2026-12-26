import 'package:sudoku/domain/entities/hint_clue.dart';

/// Descobre o próximo passo lógico de um tabuleiro.
abstract interface class TechniqueFinder {
  /// [values] são os 81 números (0 = vazia), sem erros. `null` se nenhuma
  /// técnica conhecida avança.
  HintClue? next(List<int> values);
}
