import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/settings.dart';

/// Guarda as preferências do jogador.
abstract interface class SettingsRepository {
  /// Preferências salvas; os valores padrão quando não há nada ou a leitura
  /// falha.
  Future<Settings> load();

  Future<Result<void>> save(Settings settings);
}
