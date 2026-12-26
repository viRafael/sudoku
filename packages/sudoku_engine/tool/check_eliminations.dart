// Compara com a solução todas as eliminações do avaliador, em puzzles de
// Especialista. Sai com código 1 se alguma tirar o valor certo.
// ignore_for_file: avoid_print, invalid_use_of_visible_for_testing_member
//
//   dart run tool/check_eliminations.dart [puzzles] [isolates]
//
// Conta de dois jeitos:
// - "na resolução": o caminho do avaliador, sempre com a técnica mais simples;
// - "em cada posição": as técnicas novas aplicadas a todas as posições desse
//   caminho, mesmo quando havia uma mais simples.
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:sudoku_engine/src/grid.dart';
import 'package:sudoku_engine/sudoku_engine.dart';

/// Faixa do Especialista em lib/domain/entities/difficulty.dart, no app.
final GenerationProfile expert = GenerationProfile(
  minClues: 22,
  maxClues: 27,
  minScore: 4.2,
  maxScore: 6,
);

const List<Technique> newTechniques = [
  Technique.wWing,
  Technique.uniqueRectangle,
  Technique.xyChain,
];

/// Usos, candidatos eliminados e erros de uma técnica.
class Tally {
  int uses = 0;
  int eliminated = 0;
  int errors = 0;

  void check(LogicStep step, List<int> solution) {
    uses++;
    eliminated += step.eliminated.length;
    errors += step.eliminated.where((c) => solution[c.cell] == c.value).length;
    final placed = step.placement;
    if (placed != null && solution[placed.cell] != placed.value) errors++;
  }

  void add(Tally other) {
    uses += other.uses;
    eliminated += other.eliminated;
    errors += other.errors;
  }

  @override
  String toString() => '$uses usos, $eliminated eliminações, $errors erros';
}

typedef Report = ({
  Map<Technique, Tally> solving,
  Map<Technique, Tally> everywhere,
  int controlErrors,
});

Report _empty() => (
  solving: {for (final t in Technique.values) t: Tally()},
  everywhere: {for (final t in newTechniques) t: Tally()},
  controlErrors: 0,
);

Report checkSeeds(int from, int to) {
  final r = _empty();
  final control = Tally();
  const rater = Rater();
  for (var seed = from; seed < to; seed++) {
    final p = const Generator().generate(expert, random: Random(seed));
    if (const Solver().countSolutions(p.givens) != 1 ||
        !Validator.isSolved(p.solution) ||
        !Validator.matchesSolution(p.givens, p.solution)) {
      throw StateError('puzzle inválido na semente $seed');
    }
    // Controle: contra uma solução errada, a conferência tem que acusar.
    final wrong = [for (final v in p.solution) v % size + 1];
    final values = List<int>.of(p.givens);
    final cand = candidatesOf(values);
    while (values.contains(0)) {
      for (final t in newTechniques) {
        final step = rater.tryTechnique(values, cand, t);
        if (step == null) continue;
        r.everywhere[t]!.check(step, p.solution);
        control.check(step, wrong);
      }
      LogicStep? step;
      for (final t in Technique.values) {
        step = rater.tryTechnique(values, cand, t);
        if (step != null) break;
      }
      if (step == null) throw StateError('travou na semente $seed');
      r.solving[step.technique]!.check(step, p.solution);
      for (final c in step.eliminated) {
        cand[c.cell] &= ~bitOf(c.value);
      }
      final placed = step.placement;
      if (placed == null) continue;
      values[placed.cell] = placed.value;
      cand[placed.cell] = 0;
      for (final unit in units) {
        if (!unit.contains(placed.cell)) continue;
        for (final i in unit) {
          cand[i] &= ~bitOf(placed.value);
        }
      }
    }
    // O caminho refeito aqui tem que ser o do avaliador.
    if (!Validator.matchesSolution(values, p.solution)) {
      throw StateError('solução diferente na semente $seed');
    }
  }
  return (
    solving: r.solving,
    everywhere: r.everywhere,
    controlErrors: control.errors,
  );
}

/// Candidatos de cada célula vazia, só pelas regras do jogo.
List<int> candidatesOf(List<int> cells) {
  final cand = [
    for (final v in cells)
      if (v == 0) allCandidates else 0,
  ];
  for (final unit in units) {
    final used = unit.fold(
      0,
      (m, i) => cells[i] == 0 ? m : m | bitOf(cells[i]),
    );
    for (final i in unit) {
      cand[i] &= ~used;
    }
  }
  return cand;
}

Future<void> main(List<String> args) async {
  final n = args.isEmpty ? 1000 : int.parse(args.first);
  final jobs = args.length > 1 ? int.parse(args[1]) : 4;
  final parts = await Future.wait([
    for (var j = 0; j < jobs; j++) _spawn(n * j ~/ jobs, n * (j + 1) ~/ jobs),
  ]);
  final total = _empty();
  var control = 0;
  for (final part in parts) {
    part.solving.forEach((t, v) => total.solving[t]!.add(v));
    part.everywhere.forEach((t, v) => total.everywhere[t]!.add(v));
    control += part.controlErrors;
  }
  print('$n puzzles de Especialista');
  print('na resolução:');
  total.solving.forEach((t, v) => print('  ${t.name}: $v'));
  print('técnicas novas, em cada posição:');
  total.everywhere.forEach((t, v) => print('  ${t.name}: $v'));
  print('controle (solução errada de propósito): $control erros acusados');
  final errors = [
    ...total.solving.values,
    ...total.everywhere.values,
  ].fold(0, (sum, v) => sum + v.errors);
  print('erros: $errors');
  if (errors > 0 || control == 0) exitCode = 1;
}

/// Fora do `main`, para o Isolate não levar nada além dos dois números.
Future<Report> _spawn(int from, int to) =>
    Isolate.run(() => checkSeeds(from, to));
