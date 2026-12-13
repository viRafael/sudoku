import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';

/// Carrega a partida salva, se houver.
///
/// Uma falha de leitura é tratada como "sem partida salva": o app sempre
/// abre.
class ResumeSavedGame {
  const new(this._repository);

  final GameRepository _repository;

  Future<GameSession?> call() async {
    final result = await _repository.load();
    final session = result.valueOrNull;
    if (session == null || session.isCompleted) return null;
    return session;
  }
}
