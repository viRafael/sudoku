import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku/data/repositories/prefs_settings_repository.dart';
import 'package:sudoku/domain/entities/settings.dart';

void main() {
  Future<PrefsSettingsRepository> repoWith(Map<String, Object> values) async {
    SharedPreferences.setMockInitialValues(values);
    return PrefsSettingsRepository(await SharedPreferences.getInstance());
  }

  test('sem nada salvo: valores padrão', () async {
    final repo = await repoWith({});
    expect(await repo.load(), Settings.defaults);
  });

  test('salva e lê todas as preferências', () async {
    final repo = await repoWith({});
    const s = Settings(
      language: AppLanguage.english,
      theme: AppTheme.system,
      highlightErrors: false,
      highlightSameNumbers: false,
      highlightUnits: false,
      showTimer: false,
      hideCompletedNumbers: false,
      dynamicColors: true,
      explainHints: false,
      numberFirst: true,
      highlightConflicts: true,
      vibration: false,
      sound: true,
    );
    expect((await repo.save(s)).isOk, isTrue);
    final again = PrefsSettingsRepository(
      await SharedPreferences.getInstance(),
    );
    expect(await again.load(), s);
  });

  test('valores desconhecidos ou de tipo errado voltam ao padrão', () async {
    final repo = await repoWith({
      PrefsSettingsRepository.kTheme: 'neon',
      PrefsSettingsRepository.kLanguage: 'fr',
      PrefsSettingsRepository.kSound: 'sim',
      PrefsSettingsRepository.kShowTimer: false,
    });
    final s = await repo.load();
    expect(s.theme, Settings.defaults.theme);
    expect(s.language, Settings.defaults.language);
    expect(s.sound, Settings.defaults.sound);
    expect(s.showTimer, isFalse);
  });
}
