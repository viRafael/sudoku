import 'package:sudoku/data/services/engine_daily_source.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku_engine/sudoku_engine.dart';

/// Gera o tabuleiro de [puzzle] e o confere do zero, sem confiar na nota que o
/// gerador devolve. `problem` é `null` se estiver tudo certo.
({String givens, String? problem}) checkDaily(DailyPuzzle puzzle) {
  final Puzzle board;
  try {
    board = EngineDailySource.boardFor(puzzle);
  } on GenerationException catch (e) {
    return (givens: '$puzzle', problem: '$e');
  }
  final level = puzzle.level;
  final rating = const Rater().rate(board.givens);
  final clues = board.givens.where((v) => v != 0).length;
  final solved = const Solver().solve(board.givens);
  final problem = clues < level.minClues || clues > level.maxClues
      ? '$clues pistas'
      : const Solver().countSolutions(board.givens) != 1
      ? 'sem solução única'
      : solved!.join() != board.solution.join()
      ? 'solução errada'
      // Acima da faixa do Especialista só há contradição.
      : rating.score >= Technique.contradiction.score
      ? 'exige contradição'
      : !EngineDailySource.profileOf(puzzle).accepts(rating)
      ? 'nota ${rating.score} fora do perfil'
      : null;
  return (givens: board.givens.join(), problem: problem);
}

/// Soma de verificação de 32 bits, que depende da ordem.
int foldHash(int hash, int value) => (hash * 31 + value) & 0xFFFFFFFF;

int foldBoard(int hash, String givens) => givens.codeUnits.fold(hash, foldHash);
