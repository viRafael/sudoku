import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/repositories/settings_repository.dart';

/// Salva as preferências alteradas.
class UpdateSettings {
  const new(this._repository);

  final SettingsRepository _repository;

  Future<Result<void>> call(Settings settings) => _repository.save(settings);
}
