import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/usecases/update_settings.dart';
import 'package:sudoku/presentation/di.dart';

final settingsControllerProvider =
    NotifierProvider<SettingsController, Settings>(SettingsController.new);

/// Guarda as configurações em memória e as persiste a cada mudança.
class SettingsController extends Notifier<Settings> {
  @override
  Settings build() => ref.watch(initialSettingsProvider);

  Future<void> update(Settings Function(Settings) change) async {
    final next = change(state);
    if (next == state) return;
    state = next;
    await UpdateSettings(ref.read(settingsRepositoryProvider))(next);
  }
}
