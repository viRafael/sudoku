import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';

/// Tabuleiros dos modos à parte do clássico.
abstract interface class ModePuzzles {
  /// Tabuleiros que não se resolvem sem [technique]. O nível pedido na geração
  /// não muda nada.
  PuzzleGenerator training(HintTechnique technique);

  /// Tabuleiros de [variant], no nível pedido.
  PuzzleGenerator variant(Variant variant);

  /// As pistas de um tabuleiro fixo para explicar [technique]: ela é o próximo
  /// passo dele.
  List<int> example(HintTechnique technique);
}
