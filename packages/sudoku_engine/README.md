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
dart run tool/check_eliminations.dart  # eliminações × solução, em 1000 puzzles
```

Medição em código compilado (AOT) num PC (i7-13620H), 1000 puzzles por nível, com
cinco medições em paralelo. Nenhuma geração falhou em 200 tentativas:

| Nível (app) | Pistas | Nota | Mediana | p95 | Máx. | Tentativas (mediana, máx.) | Técnica mais difícil |
|---|---|---|---|---|---|---|---|
| Fácil | 36–40 | ≤ 1,5 | 1 ms | 1 ms | 9 ms | 1, 2 | hidden single no bloco 93%, na linha 7% |
| Médio | 30–35 | 2,3–2,8 | 39 ms | 183 ms | 471 ms | 12, 118 | naked single 55%, pointing 36%, claiming 9% |
| Difícil | 26–31 | 3,0–4,1 | 43 ms | 205 ms | 568 ms | 7, 61 | Skyscraper 52%, naked pair 26%, hidden pair 10%, outras 12% |
| Especialista | 22–27 | 4,2–6,0 | 51 ms | 228 ms | 532 ms | 6, 54 | XY-Chain 44%, XY-Wing 28%, W-Wing 18%, outras 10% |

O Médio também pede dois passos de nota 2,3 ou mais, e o Difícil, três de 2,6 ou
mais (`GenerationProfile.minSteps`). A `contradiction` continua no avaliador só
para explicar partidas salvas antes dessas faixas.

`tool/check_eliminations.dart` compara com a solução tudo o que o avaliador
elimina. Em 1000 puzzles de Especialista, nenhum erro:

| Técnica | Usos na resolução | Eliminações | Usos em cada posição | Eliminações | Erros |
|---|---|---|---|---|---|
| W-Wing | 406 | 589 | 10.781 | 16.200 | 0 |
| Unique Rectangle | 105 | 210 | 5.820 | 11.640 | 0 |
| XY-Chain | 796 | 1.123 | 24.157 | 34.347 | 0 |

"Em cada posição" aplica a técnica mesmo quando havia uma mais simples; a mesma
eliminação pode aparecer em posições seguidas.
