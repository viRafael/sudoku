import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/repositories/settings_repository.dart';

/// Lê as preferências, com valores padrão quando não há nada salvo.
class LoadSettings {
  const new(this._repository);

  final SettingsRepository _repository;

  Future<Settings> call() => _repository.load();
}
