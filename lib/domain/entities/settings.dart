import 'package:meta/meta.dart';

/// Idioma da interface. [system] segue o idioma do celular.
enum AppLanguage { system, portugueseBrazil, english }

/// Tema da interface. [system] segue o modo do celular.
enum AppTheme { light, dark, system }

/// Preferências do jogador.
@immutable
final class Settings {
  const new({
    this.language = AppLanguage.system,
    this.theme = AppTheme.light,
    this.highlightErrors = true,
    this.showTimer = true,
    this.hideCompletedNumbers = true,
    this.vibration = true,
    this.sound = false,
  });

  /// Valores padrão: idioma do celular, tema claro (sistema de design),
  /// destaques e cronômetro ligados, vibração ligada e som desligado, como
  /// nas telas de referência.
  static const defaults = Settings();

  final AppLanguage language;
  final AppTheme theme;
  final bool highlightErrors;
  final bool showTimer;
  final bool hideCompletedNumbers;
  final bool vibration;
  final bool sound;

  Settings copyWith({
    AppLanguage? language,
    AppTheme? theme,
    bool? highlightErrors,
    bool? showTimer,
    bool? hideCompletedNumbers,
    bool? vibration,
    bool? sound,
  }) => Settings(
    language: language ?? this.language,
    theme: theme ?? this.theme,
    highlightErrors: highlightErrors ?? this.highlightErrors,
    showTimer: showTimer ?? this.showTimer,
    hideCompletedNumbers: hideCompletedNumbers ?? this.hideCompletedNumbers,
    vibration: vibration ?? this.vibration,
    sound: sound ?? this.sound,
  );

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.language == language &&
      other.theme == theme &&
      other.highlightErrors == highlightErrors &&
      other.showTimer == showTimer &&
      other.hideCompletedNumbers == hideCompletedNumbers &&
      other.vibration == vibration &&
      other.sound == sound;

  @override
  int get hashCode => Object.hash(
    language,
    theme,
    highlightErrors,
    showTimer,
    hideCompletedNumbers,
    vibration,
    sound,
  );
}
