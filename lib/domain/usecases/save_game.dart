import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';

/// Salva a partida em andamento.
class SaveGame {
  const new(this._repository);

  final GameRepository _repository;

  Future<Result<void>> call(GameSession session) => _repository.save(session);
}
