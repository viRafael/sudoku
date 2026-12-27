import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/repositories/stats_repository.dart';

/// Partida e estatísticas de cada modo, longe das do clássico.
abstract interface class ModeRepository {
  /// A partida em andamento de [mode].
  GameRepository gameOf(GameMode mode);

  /// As estatísticas de [mode], ou `null` se ele não conta.
  StatsRepository? statsOf(GameMode mode);
}
