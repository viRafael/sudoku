# sudoku_engine

Motor de Sudoku 9×9 em Dart puro, sem Flutter.

- `Solver`: backtracking com máscaras de bits e heurística MRV. `solve` devolve a
  solução; `countSolutions` conta até um limite (2 por padrão) para decidir a
  unicidade.
- `Rater`: resolve o puzzle como uma pessoa, sempre com a técnica mais simples
  disponível, e dá uma nota (`Rating.score`) igual à da técnica mais difícil
  usada. São 19 técnicas, de hidden single no bloco (1,2) a contradição de um
  nível (7,0), passando por pointing, pares e trios, X-Wing, Swordfish,
  Skyscraper, 2-String Kite, XY-Wing, XYZ-Wing, W-Wing, Unique Rectangle e XY-Chain. O que não resolve recebe 10.
- `Rater.nextStep`: a próxima técnica a aplicar, a linha, coluna ou bloco onde
  olhar e a primeira célula que se resolve a partir dela.
- `Rater.explain`: todos os passos até o próximo número (`LogicStep`), cada um
  com as células do padrão, os candidatos usados e os eliminados. Só entram os
  passos de que o número depende.
- `Generator`: cria uma solução aleatória (com bandas, pilhas, linhas e colunas
  embaralhadas, para não haver viés de posição) e remove pistas em ordem
  aleatória mantendo a solução única. Ao chegar à meta de pistas sorteada, avalia
  a cada remoção: aceita quando a nota cai na faixa do `GenerationProfile`,
  continua cavando se estiver abaixo e recomeça se passar. Aceita um `Random`
  semeado, o que torna a geração reproduzível nos testes.
- `Validator`: tabuleiro resolvido, consistente e compatível com a solução.

Tabuleiros são `List<int>` de 81 valores, linha a linha; 0 é célula vazia.

```bash
dart test
dart run coverage:test_with_coverage
dart run tool/measure.dart 500   # tempo e distribuição de notas por nível
```

Medição em JIT num PC (Ryzen 5 5500), 200 puzzles por nível:

| Nível (app) | Pistas | Nota | Média | p99 | Máx. | Técnica mais difícil |
|---|---|---|---|---|---|---|
| Fácil | 36–40 | ≤ 1,2 | 0,3 ms | 0,8 ms | 0,8 ms | hidden single no bloco (100%) |
| Médio | 30–35 | 1,5–2,3 | 0,6 ms | 2,6 ms | 4,1 ms | hidden single na linha (90%), naked single |
| Difícil | 26–31 | 2,6–4,1 | 4,0 ms | 17 ms | 28 ms | pointing, Skyscraper, naked pair, claiming… |
| Especialista | 22–27 | 4,2–7,0 | 9,3 ms | 39 ms | 46 ms | contradição (75%), XY-Wing, XYZ-Wing |

Num celular intermediário, espere de 2 a 5 vezes mais.
