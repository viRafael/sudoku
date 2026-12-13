import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';

/// Encerra uma partida concluída: apaga o salvamento, para que a tela inicial
/// não ofereça "Continuar".
class CompleteGame {
  const new(this._repository);

  final GameRepository _repository;

  Future<Result<void>> call(GameSession session) {
    if (!session.isCompleted) {
      return Future.syncValue(
        Err(StateError('a partida ainda não foi concluída')),
      );
    }
    return _repository.clear();
  }
}
