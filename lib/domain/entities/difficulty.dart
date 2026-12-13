/// Níveis de dificuldade, tratados como dados: cada nível é um perfil com a
/// faixa de pistas iniciais e a faixa de nota do puzzle.
///
/// A nota é a da técnica mais difícil que o puzzle exige (escala do motor,
/// próxima da do Sudoku Explainer). As faixas não se sobrepõem, então cada
/// nível pede um tipo de raciocínio:
///
/// | Nível | Pistas | Nota | O que exige |
/// |---|---|---|---|
/// | Fácil | 36–40 | até 1,2 | só achar o lugar do número no bloco |
/// | Médio | 30–35 | 1,5–2,3 | linha e coluna, célula com um só candidato |
/// | Difícil | 26–31 | 2,6–4,1 | pointing, pares e trios, X-Wing, Skyscraper |
/// | Especialista | 22–27 | 4,2–7,0 | XY-Wing, XYZ-Wing, contradição curta |
///
/// Um nível novo é uma entrada nova, sem mudar o gerador.
enum Difficulty {
  easy(minClues: 36, maxClues: 40, minScore: 0, maxScore: 1.2),
  medium(minClues: 30, maxClues: 35, minScore: 1.5, maxScore: 2.3),
  hard(minClues: 26, maxClues: 31, minScore: 2.6, maxScore: 4.1),
  expert(minClues: 22, maxClues: 27, minScore: 4.2, maxScore: 7);

  new({
    required this.minClues,
    required this.maxClues,
    required this.minScore,
    required this.maxScore,
  });

  final int minClues;
  final int maxClues;
  final double minScore;
  final double maxScore;
}
