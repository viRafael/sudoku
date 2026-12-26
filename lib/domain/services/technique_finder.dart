import 'package:sudoku/domain/entities/hint.dart';

/// Descobre o próximo passo lógico de um tabuleiro.
abstract interface class TechniqueFinder {
  /// Os passos até o próximo número. [values] são os 81 números (0 = vazia),
  /// sem erros. `null` se nenhuma técnica conhecida avança.
  LogicHint? explain(List<int> values);
}
