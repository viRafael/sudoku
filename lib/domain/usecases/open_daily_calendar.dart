import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/daily_progress.dart';
import 'package:sudoku/domain/repositories/daily_repository.dart';

/// Lê os dias concluídos para mostrar. Se as marcas recomeçaram, o resultado
/// traz o aviso, que não volta a aparecer na próxima vez.
class OpenDailyCalendar {
  const new(this._repository);

  final DailyRepository _repository;

  Future<Result<DailyProgress>> call() async {
    final result = await _repository.load();
    if (result.valueOrNull?.restarted ?? false) {
      await _repository.acknowledgeRestart();
    }
    return result;
  }
}
