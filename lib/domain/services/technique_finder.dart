import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/variant.dart';

/// Descobre o próximo passo lógico de um tabuleiro.
abstract interface class TechniqueFinder {
  /// Os passos até o próximo número. [values] são os números de um tabuleiro
  /// de [variant] (0 = vazia), sem erros. `null` se nenhuma técnica conhecida
  /// avança.
  LogicHint? explain(List<int> values, {Variant variant = Variant.classic});
}
