import 'dart:isolate';

import 'package:sudoku/domain/services/puzzle_checker.dart';
import 'package:sudoku_engine/sudoku_engine.dart' as engine;

/// Confere tabuleiros com o `sudoku_engine`, num Isolate separado e com limite
/// de passos.
class EnginePuzzleChecker implements PuzzleChecker {
  const new({this.useIsolate = true});

  /// Em 2.000 tabuleiros gerados (400 de cada nível, 833 do Especialista), o
  /// que mais precisou de passos usou menos de 18 mil. Este limite inteiro
  /// leva perto de 0,1 s num PC.
  static const maxSteps = 200000;

  /// Desligado em testes de widget, onde o tempo é simulado.
  final bool useIsolate;

  @override
  Future<List<int>?> solve(List<int> givens) => useIsolate
      ? Isolate.run(() => _solve(givens))
      : Future.syncValue(_solve(givens));

  static List<int>? _solve(List<int> givens) {
    const solver = engine.Solver();
    // Achar a única solução nunca dá mais passos que provar que é única.
    return solver.countSolutionsWithin(givens, maxSteps: maxSteps) == 1
        ? solver.solve(givens)
        : null;
  }
}
