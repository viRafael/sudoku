import 'dart:async';

import 'package:flutter/services.dart';
import 'package:sudoku/domain/entities/settings.dart';

/// Vibração e som, conforme as configurações.
class FeedbackService {
  const new();

  /// Toque numa tecla ou ação.
  void tap(Settings s) {
    if (s.vibration) unawaited(HapticFeedback.selectionClick());
    if (s.sound) unawaited(SystemSound.play(SystemSoundType.click));
  }

  /// Número errado.
  void mistake(Settings s) {
    if (s.vibration) unawaited(HapticFeedback.heavyImpact());
    if (s.sound) unawaited(SystemSound.play(SystemSoundType.alert));
  }

  /// Toque ignorado (pista, lápis sobre número): um clique bem leve, sem som,
  /// diferente do toque aceito.
  void rejected(Settings s) {
    if (s.vibration) unawaited(HapticFeedback.lightImpact());
  }

  /// Partida concluída.
  void completed(Settings s) {
    if (s.vibration) unawaited(HapticFeedback.mediumImpact());
  }
}
