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
    this.highlightSameNumbers = true,
    this.highlightUnits = true,
    this.showTimer = true,
    this.hideCompletedNumbers = true,
    this.dynamicColors = false,
    this.explainHints = true,
    this.numberFirst = false,
    this.highlightConflicts = false,
    this.vibration = true,
    this.sound = false,
  });

  /// Valores padrão: idioma do celular, tema claro (sistema de design),
  /// destaques, cronômetro e explicação da dica ligados, vibração ligada e som
  /// desligado.
  static const defaults = Settings();

  final AppLanguage language;
  final AppTheme theme;
  final bool highlightErrors;

  /// Destaca as ocorrências do número selecionado (RF07a).
  final bool highlightSameNumbers;

  /// Destaca a linha, a coluna e o bloco da célula selecionada (RF07).
  final bool highlightUnits;
  final bool showTimer;
  final bool hideCompletedNumbers;

  /// Usa as cores do papel de parede (Material You), se o celular oferecer.
  final bool dynamicColors;

  /// A dica explica o raciocínio antes de mostrar o número. Desligada, coloca
  /// o número direto.
  final bool explainHints;

  /// Modo "número primeiro": a tecla prende o número, e cada toque numa célula
  /// vazia o coloca ali.
  final bool numberFirst;

  /// Marca números repetidos na mesma linha, coluna ou bloco, sem olhar a
  /// solução.
  final bool highlightConflicts;
  final bool vibration;
  final bool sound;

  Settings copyWith({
    AppLanguage? language,
    AppTheme? theme,
    bool? highlightErrors,
    bool? highlightSameNumbers,
    bool? highlightUnits,
    bool? showTimer,
    bool? hideCompletedNumbers,
    bool? dynamicColors,
    bool? explainHints,
    bool? numberFirst,
    bool? highlightConflicts,
    bool? vibration,
    bool? sound,
  }) => Settings(
    language: language ?? this.language,
    theme: theme ?? this.theme,
    highlightErrors: highlightErrors ?? this.highlightErrors,
    highlightSameNumbers: highlightSameNumbers ?? this.highlightSameNumbers,
    highlightUnits: highlightUnits ?? this.highlightUnits,
    showTimer: showTimer ?? this.showTimer,
    hideCompletedNumbers: hideCompletedNumbers ?? this.hideCompletedNumbers,
    dynamicColors: dynamicColors ?? this.dynamicColors,
    explainHints: explainHints ?? this.explainHints,
    numberFirst: numberFirst ?? this.numberFirst,
    highlightConflicts: highlightConflicts ?? this.highlightConflicts,
    vibration: vibration ?? this.vibration,
    sound: sound ?? this.sound,
  );

  @override
  bool operator ==(Object other) =>
      other is Settings &&
      other.language == language &&
      other.theme == theme &&
      other.highlightErrors == highlightErrors &&
      other.highlightSameNumbers == highlightSameNumbers &&
      other.highlightUnits == highlightUnits &&
      other.showTimer == showTimer &&
      other.hideCompletedNumbers == hideCompletedNumbers &&
      other.dynamicColors == dynamicColors &&
      other.explainHints == explainHints &&
      other.numberFirst == numberFirst &&
      other.highlightConflicts == highlightConflicts &&
      other.vibration == vibration &&
      other.sound == sound;

  @override
  int get hashCode => Object.hash(
    language,
    theme,
    highlightErrors,
    highlightSameNumbers,
    highlightUnits,
    showTimer,
    hideCompletedNumbers,
    dynamicColors,
    explainHints,
    numberFirst,
    highlightConflicts,
    vibration,
    sound,
  );
}
