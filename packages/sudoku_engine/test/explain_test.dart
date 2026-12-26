import 'dart:math';

import 'package:sudoku_engine/src/grid.dart';
import 'package:sudoku_engine/sudoku_engine.dart';
import 'package:test/test.dart';

import 'fixtures.dart';

/// Candidatos iniciais de um tabuleiro, só pelos números visíveis.
List<int> candidatesOf(List<int> cells) => [
  for (var i = 0; i < cellCount; i++)
    if (cells[i] != 0)
      0
    else
      [
        for (var j = 0; j < cellCount; j++)
          if (cells[j] != 0 &&
              (rowOf[i] == rowOf[j] ||
                  colOf[i] == colOf[j] ||
                  boxOf[i] == boxOf[j]))
            bitOf(cells[j]),
      ].fold(allCandidates, (m, bit) => m & ~bit),
];

void main() {
  const rater = Rater();
  const solver = Solver();

  test('explain: um single é um passo só, com a célula e a unidade', () {
    final steps = rater.explain(classicPuzzle)!;
    expect(steps, hasLength(1));
    final step = steps.single;
    final placed = step.placement!;
    expect(placed.value, classicSolution[placed.cell]);
    expect(step.pattern, [placed.cell]);
    expect(step.used, [placed]);
    expect(step.eliminated, isEmpty);
  });

  test('explain: completo ou com conflito não tem passos', () {
    expect(rater.explain(classicSolution), isNull);
    final conflict = List<int>.filled(81, 0)
      ..[0] = 5
      ..[1] = 5;
    expect(rater.explain(conflict), isNull);
  });

  test('explain: deixa de fora as eliminações que não ajudam', () {
    final profile = GenerationProfile(minClues: 22, maxClues: 26, minScore: 4);
    var multi = 0;
    var trimmed = 0;
    for (var seed = 0; seed < 20; seed++) {
      final p = const Generator().generate(profile, random: Random(seed));
      final cells = List<int>.of(p.givens);
      while (cells.contains(0)) {
        final steps = rater.explain(cells);
        if (steps == null) break;
        if (steps.length > 1) multi++;
        // Sem o corte, o primeiro passo seria sempre o de nextStep.
        if (steps.first.technique != rater.nextStep(cells)!.technique) {
          trimmed++;
        }
        final placed = steps.last.placement!;
        cells[placed.cell] = placed.value;
      }
    }
    expect(multi, greaterThan(20));
    expect(trimmed, greaterThan(5));
  });

  // A prova não usa o avaliador: põe no tabuleiro o candidato eliminado e
  // pede ao Solver, que é força bruta, para contar as soluções.
  for (var part = 0; part < 4; part++) {
    test('explain: cada passo se sustenta, parte ${part + 1}', () {
      final profile = GenerationProfile(minClues: 22, maxClues: 26);
      for (var seed = part * 25; seed < part * 25 + 25; seed++) {
        final p = const Generator().generate(profile, random: Random(seed));
        final cells = List<int>.of(p.givens);
        while (cells.contains(0)) {
          final steps = rater.explain(cells);
          if (steps == null) break;
          _checkSteps(rater, solver, cells, steps, p.solution);
          final placed = steps.last.placement!;
          expect(placed.value, p.solution[placed.cell]);
          cells[placed.cell] = placed.value;
        }
      }
    }, timeout: const Timeout(Duration(minutes: 2)));
  }
}

void _checkSteps(
  Rater rater,
  Solver solver,
  List<int> cells,
  List<LogicStep> steps,
  List<int> solution,
) {
  // Só com os passos mostrados: se um passo necessário tivesse ficado de
  // fora, o seguinte não se repetiria a partir destes candidatos.
  final cand = candidatesOf(cells);
  for (final step in steps) {
    final reason = '$step\n$cells';
    expect(step.units, isNotEmpty, reason: reason);
    expect(step.pattern, isNotEmpty, reason: reason);
    for (final c in step.used) {
      expect(step.pattern, contains(c.cell), reason: reason);
      expect(cand[c.cell] & bitOf(c.value), isNot(0), reason: reason);
    }
    final placed = step.placement;
    if (placed != null) {
      expect(step, same(steps.last), reason: reason);
      expect(step.eliminated, isEmpty, reason: reason);
    } else {
      expect(step.eliminated, isNotEmpty, reason: reason);
    }
    for (final c in step.eliminated) {
      final trial = List<int>.of(cells)..[c.cell] = c.value;
      expect(solver.countSolutions(trial), 0, reason: reason);
    }
    // A mesma técnica, a partir só do que foi mostrado, chega ao mesmo lugar.
    if (step.technique != Technique.contradiction) {
      final reached = <Candidate>{};
      final state = List<int>.of(cand);
      while (true) {
        final again = rater.tryTechnique(cells, state, step.technique);
        if (again == null) break;
        if (again.placement case final p?) {
          reached.add(p);
          state[p.cell] = 0;
          if (placed != null) break;
        }
        for (final c in again.eliminated) {
          reached.add(c);
          state[c.cell] &= ~bitOf(c.value);
        }
      }
      if (placed == null) {
        expect(
          reached,
          containsAll(
            step.eliminated.where((c) => cand[c.cell] & bitOf(c.value) != 0),
          ),
          reason: reason,
        );
      } else {
        // Um só candidato na célula, ou um só lugar para o número na unidade.
        final bit = bitOf(placed.value);
        final alone = step.technique == Technique.nakedSingle
            ? cand[placed.cell] == bit
            : units[step.units.first].every(
                (i) => i == placed.cell || cand[i] & bit == 0,
              );
        expect(alone, isTrue, reason: reason);
      }
    }
    for (final c in step.eliminated) {
      cand[c.cell] &= ~bitOf(c.value);
    }
  }
}
