import 'package:sudoku/domain/entities/game_session.dart';

/// Retoma uma partida pausada.
class ResumeGame {
  const new();

  GameSession call(GameSession session) =>
      session.isPaused ? session.copyWith(isPaused: false) : session;
}
