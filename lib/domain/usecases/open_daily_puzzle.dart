import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/daily_repository.dart';
import 'package:sudoku/domain/services/daily_puzzle_source.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';
import 'package:sudoku/domain/services/today.dart';
import 'package:sudoku/domain/usecases/resume_saved_game.dart';

/// O tabuleiro pedido não pode ser aberto: ainda não chegou o dia, é anterior
/// ao primeiro desafio ou já foi concluído.
final class DailyNotOpen implements Exception {
  const new(this.puzzle);

  final DailyPuzzle puzzle;

  @override
  String toString() => 'DailyNotOpen: $puzzle';
}

/// Abre um tabuleiro do desafio diário: a partida guardada, se houver, ou uma
/// nova com o tabuleiro da data. As outras partidas não mudam.
class OpenDailyPuzzle {
  const new(this._repository, this._source, this._today);

  final DailyRepository _repository;
  final DailyPuzzleSource _source;
  final Today _today;

  Future<Result<GameSession>> call(DailyPuzzle puzzle) async {
    final progress = (await _repository.load()).valueOrNull;
    if (!puzzle.date.isOpen(_today()) || (progress?.isDone(puzzle) ?? false)) {
      return Err(DailyNotOpen(puzzle), StackTrace.current);
    }
    final games = _repository.gameOf(puzzle);
    final saved = await ResumeSavedGame(games)();
    if (saved != null) return Ok(saved);
    final GeneratedPuzzle board;
    try {
      board = await _source.generate(puzzle);
    } on Object catch (e, st) {
      return Err(e, st);
    }
    final session = GameSession.start(
      difficulty: puzzle.level,
      givens: board.givens,
      solution: board.solution,
    );
    // Uma falha ao gravar não impede a partida: a próxima jogada tenta de novo.
    await games.save(session);
    return Ok(session);
  }
}
