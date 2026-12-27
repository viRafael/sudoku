/// O que uma partida permite.
enum GameRules {
  /// Partida normal e desafio diário.
  normal(canPause: true, canHint: true, alwaysShowMistakes: false),

  /// Duelo: o tempo não para, e as duas pessoas jogam nas mesmas condições.
  duel(canPause: false, canHint: false, alwaysShowMistakes: true);

  new({
    required this.canPause,
    required this.canHint,
    required this.alwaysShowMistakes,
  });

  /// Sem pausa, o tempo vem inteiro do relógio da partida, inclusive com o app
  /// fora da tela.
  final bool canPause;
  final bool canHint;

  /// O aviso de erro vale mesmo desligado nas configurações, que não mudam.
  final bool alwaysShowMistakes;
}
