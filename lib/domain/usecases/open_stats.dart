import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/repositories/stats_repository.dart';

/// Lê as estatísticas para mostrar. Se a contagem recomeçou, o resultado traz
/// o aviso, que não volta a aparecer na próxima vez.
class OpenStats {
  const new(this._repository);

  final StatsRepository _repository;

  Future<Result<GameStats>> call() async {
    final result = await _repository.load();
    if (result.valueOrNull?.restarted ?? false) {
      await _repository.update((s) => s.acknowledged());
    }
    return result;
  }
}
