# sudoku_engine

Motor de Sudoku 9×9 em Dart puro, sem Flutter.

- `Solver`: backtracking com máscaras de bits e heurística MRV. `solve` devolve a
  solução; `countSolutions` conta até um limite (2 por padrão) para decidir a
  unicidade.
- `Generator`: cria uma solução aleatória e remove pistas em ordem aleatória,
  mantendo a solução única, até a faixa de pistas do `GenerationProfile`. Aceita
  um `Random` semeado, o que torna a geração reproduzível nos testes.
- `Rater`: diz se um puzzle se resolve só com naked e hidden singles. Usado para
  que Fácil e Médio dispensem tentativa e erro e Especialista exija mais.
- `Validator`: tabuleiro resolvido, consistente e compatível com a solução.

Tabuleiros são `List<int>` de 81 valores, linha a linha; 0 é célula vazia.

```bash
dart test
dart run coverage:test_with_coverage
```
