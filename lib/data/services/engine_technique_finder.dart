import 'package:sudoku/domain/entities/hint_clue.dart';
import 'package:sudoku/domain/services/technique_finder.dart';
import 'package:sudoku_engine/sudoku_engine.dart' as engine;

/// Procura a próxima técnica com o avaliador do `sudoku_engine`.
///
/// Roda na thread da interface: um passo leva bem menos que um quadro.
class EngineTechniqueFinder implements TechniqueFinder {
  const new();

  @override
  HintClue? next(List<int> values) {
    final step = const engine.Rater().nextStep(values);
    if (step == null) return null;
    return HintClue(
      technique: techniqueFor(step.technique),
      unit: step.unit,
      cell: step.cell,
    );
  }

  /// Os nomes são os mesmos nos dois enums; um teste confere.
  static HintTechnique techniqueFor(engine.Technique t) =>
      HintTechnique.values.byName(t.name);
}
