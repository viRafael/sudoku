import 'package:sudoku/domain/entities/game_session.dart';

/// Pausa a partida e soma ao tempo acumulado o trecho em curso.
class PauseGame {
  const new();

  /// [running] é o tempo jogado desde a última retomada, medido pelo
  /// cronômetro da interface.
  GameSession call(GameSession session, Duration running) {
    if (session.isPaused) return session;
    return session.copyWith(isPaused: true, elapsed: session.elapsed + running);
  }
}
