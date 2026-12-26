/// Níveis de dificuldade, tratados como dados: cada nível é um perfil com a
/// faixa de pistas iniciais, a faixa de nota do puzzle e um mínimo de passos
/// trabalhosos.
///
/// A nota é a da técnica mais difícil que o puzzle exige (escala do motor,
/// próxima da do Sudoku Explainer). As faixas não se sobrepõem, então cada
/// nível pede um tipo de raciocínio:
///
/// | Nível | Pistas | Nota | O que exige |
/// |---|---|---|---|
/// | Fácil | 36–40 | até 1,5 | só achar o único lugar do número |
/// | Médio | 30–35 | 2,3–2,8 | célula com um só candidato, pointing |
/// | Difícil | 26–31 | 3,0–4,1 | pares e trios, X-Wing, Skyscraper |
/// | Especialista | 22–27 | 4,2–6,0 | asas, retângulo único e cadeias |
///
/// O Médio pede pelo menos dois passos além de achar o único lugar; o Difícil,
/// pelo menos três eliminações. Nenhum nível exige tentativa e erro.
///
/// Em 30% das partidas, o Difícil vai só até 3,8. Sem isso, metade delas teria
/// o Skyscraper como técnica mais difícil.
///
/// Um nível novo é uma entrada nova, sem mudar o gerador. Os nomes vão para o
/// arquivo da partida salva: não podem mudar.
enum Difficulty {
  easy(minClues: 36, maxClues: 40, minScore: 0, maxScore: 1.5),
  medium(
    minClues: 30,
    maxClues: 35,
    minScore: 2.3,
    maxScore: 2.8,
    minSteps: 2,
    stepsFrom: 2.3,
  ),
  hard(
    minClues: 26,
    maxClues: 31,
    minScore: 3,
    maxScore: 4.1,
    minSteps: 3,
    stepsFrom: 2.6,
    cappedShare: 0.3,
    cappedMaxScore: 3.8,
  ),
  expert(minClues: 22, maxClues: 27, minScore: 4.2, maxScore: 6);

  new({
    required this.minClues,
    required this.maxClues,
    required this.minScore,
    required this.maxScore,
    this.minSteps = 0,
    this.stepsFrom = 0,
    this.cappedShare = 0,
    double? cappedMaxScore,
  }) : cappedMaxScore = cappedMaxScore ?? maxScore;

  final int minClues;
  final int maxClues;
  final double minScore;
  final double maxScore;

  /// Mínimo de passos com técnicas de nota [stepsFrom] ou maior.
  final int minSteps;
  final double stepsFrom;

  /// Parte das partidas (0 a 1) que usa [cappedMaxScore] no lugar de
  /// [maxScore], para variar as técnicas do nível.
  final double cappedShare;
  final double cappedMaxScore;
}
