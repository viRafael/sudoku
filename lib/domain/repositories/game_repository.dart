import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/game_session.dart';

/// Guarda a única partida em andamento.
abstract interface class GameRepository {
  /// Partida salva, `Ok(null)` se não houver, ou `Err` se a leitura falhar.
  Future<Result<GameSession?>> load();

  Future<Result<void>> save(GameSession session);

  Future<Result<void>> clear();
}
