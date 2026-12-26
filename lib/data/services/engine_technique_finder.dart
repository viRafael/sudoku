import 'package:sudoku/domain/entities/hint.dart';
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

  @override
  LogicHint? explain(List<int> values) {
    final steps = const engine.Rater().explain(values);
    if (steps == null) return null;
    return LogicHint([
      for (final s in steps)
        HintStep(
          technique: techniqueFor(s.technique),
          units: s.units,
          pattern: s.pattern,
          used: s.used,
          eliminated: s.eliminated,
          placement: s.placement,
        ),
    ]);
  }

  /// Os nomes são os mesmos nos dois enums; um teste confere.
  static HintTechnique techniqueFor(engine.Technique t) =>
      HintTechnique.values.byName(t.name);
}
