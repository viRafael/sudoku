import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/domain/services/technique_finder.dart';
import 'package:sudoku_engine/sudoku_engine.dart' as engine;

/// Procura a próxima técnica com o avaliador do `sudoku_engine`.
///
/// Roda na thread da interface: um passo leva bem menos que um quadro.
class EngineTechniqueFinder implements TechniqueFinder {
  const new();

  @override
  LogicHint? explain(List<int> values, {Variant variant = Variant.classic}) {
    final steps = engine.Rater(variant: engineVariant(variant)).explain(values);
    if (steps == null) return null;
    return LogicHint([
      for (final s in steps)
        HintStep(
          technique: techniqueFor(s.technique),
          units: [for (final u in s.units) _unitFor(u, variant)],
          pattern: s.pattern,
          used: s.used,
          eliminated: s.eliminated,
          placement: s.placement,
        ),
    ]);
  }

  /// O motor numera as unidades de seguida; o domínio reserva nove de cada
  /// tipo em todo tabuleiro.
  static int _unitFor(int unit, Variant v) =>
      unit ~/ v.size * 9 + unit % v.size;

  static engine.Variant engineVariant(Variant v) =>
      engine.Variant.values.byName(v.name);

  /// Os nomes são os mesmos nos dois enums; um teste confere.
  static HintTechnique techniqueFor(engine.Technique t) =>
      HintTechnique.values.byName(t.name);
}
