import 'dart:developer' as developer;

import 'package:shared_preferences/shared_preferences.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/repositories/settings_repository.dart';

/// Guarda as preferências em `shared_preferences`, uma chave por campo.
///
/// Valores ausentes ou desconhecidos (por exemplo, um tema removido numa
/// versão futura) voltam ao padrão, campo a campo.
class PrefsSettingsRepository implements SettingsRepository {
  new(this._prefs);

  static const _prefix = 'settings.';
  static const kLanguage = '${_prefix}language';
  static const kTheme = '${_prefix}theme';
  static const kHighlightErrors = '${_prefix}highlightErrors';
  static const kHighlightSameNumbers = '${_prefix}highlightSameNumbers';
  static const kHighlightUnits = '${_prefix}highlightUnits';
  static const kShowTimer = '${_prefix}showTimer';
  static const kHideCompleted = '${_prefix}hideCompletedNumbers';
  static const kDynamicColors = '${_prefix}dynamicColors';
  static const kExplainHints = '${_prefix}explainHints';
  static const kNumberFirst = '${_prefix}numberFirst';
  static const kHighlightConflicts = '${_prefix}highlightConflicts';
  static const kVibration = '${_prefix}vibration';
  static const kSound = '${_prefix}sound';

  final SharedPreferences _prefs;

  @override
  Future<Settings> load() async {
    const d = Settings.defaults;
    try {
      return Settings(
        language: _enum(AppLanguage.values, kLanguage, d.language),
        theme: _enum(AppTheme.values, kTheme, d.theme),
        highlightErrors: _bool(kHighlightErrors, d.highlightErrors),
        highlightSameNumbers: _bool(
          kHighlightSameNumbers,
          d.highlightSameNumbers,
        ),
        highlightUnits: _bool(kHighlightUnits, d.highlightUnits),
        showTimer: _bool(kShowTimer, d.showTimer),
        hideCompletedNumbers: _bool(kHideCompleted, d.hideCompletedNumbers),
        dynamicColors: _bool(kDynamicColors, d.dynamicColors),
        explainHints: _bool(kExplainHints, d.explainHints),
        numberFirst: _bool(kNumberFirst, d.numberFirst),
        highlightConflicts: _bool(kHighlightConflicts, d.highlightConflicts),
        vibration: _bool(kVibration, d.vibration),
        sound: _bool(kSound, d.sound),
      );
    } on Object catch (e, st) {
      developer.log(
        'leitura das configurações falhou',
        name: 'sudoku.data',
        error: e,
        stackTrace: st,
      );
      return d;
    }
  }

  @override
  Future<Result<void>> save(Settings s) async {
    try {
      final ok = await Future.wait([
        _prefs.setString(kLanguage, s.language.name),
        _prefs.setString(kTheme, s.theme.name),
        _prefs.setBool(kHighlightErrors, s.highlightErrors),
        _prefs.setBool(kHighlightSameNumbers, s.highlightSameNumbers),
        _prefs.setBool(kHighlightUnits, s.highlightUnits),
        _prefs.setBool(kShowTimer, s.showTimer),
        _prefs.setBool(kHideCompleted, s.hideCompletedNumbers),
        _prefs.setBool(kDynamicColors, s.dynamicColors),
        _prefs.setBool(kExplainHints, s.explainHints),
        _prefs.setBool(kNumberFirst, s.numberFirst),
        _prefs.setBool(kHighlightConflicts, s.highlightConflicts),
        _prefs.setBool(kVibration, s.vibration),
        _prefs.setBool(kSound, s.sound),
      ]);
      return ok.every((v) => v)
          ? const Ok(null)
          : Err(StateError('shared_preferences recusou a gravação'));
    } on Object catch (e, st) {
      return Err(e, st);
    }
  }

  T _enum<T extends Enum>(List<T> values, String key, T fallback) {
    final raw = _prefs.get(key);
    if (raw is! String) return fallback;
    for (final v in values) {
      if (v.name == raw) return v;
    }
    return fallback;
  }

  bool _bool(String key, bool fallback) {
    final raw = _prefs.get(key);
    return raw is bool ? raw : fallback;
  }
}
