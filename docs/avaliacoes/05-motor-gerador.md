# Avaliação: motor gerador

Revisão de um especialista em algoritmos de Sudoku. Todos os números abaixo foram medidos neste PC (Ryzen 5 5500, Dart 3.14.3), em JIT e AOT (`dart compile exe`). Os scripts estão fora do repositório.

**Nota: 6/10.** O solver, a contagem de soluções e a unicidade estão corretos e são rápidos: o pior caso medido do Especialista foi 24 ms em AOT, folgado em relação ao RNF05. O ponto fraco é a classificação. 85% dos puzzles Difícil se resolvem só com singles, como os do Médio, e 7,8% deles exigem raciocínio por contradição, que é mais pesado do que o exigido por 23% dos puzzles Especialista. Por isso o critério de aceite "os quatro níveis diferem em dificuldade" não é cumprido entre Médio, Difícil e Especialista. A correção cabe com folga em 1 s no celular.

## O que funciona bem

- **O solver está correto e é enxuto.** Usa máscaras de bits por linha, coluna e bloco e escolhe primeiro a casa com menos candidatos (MRV), com saída antecipada quando uma casa tem candidato único (`solver.dart:78-92`). `countSolutions` respeita o limite: limite 1 no tabuleiro vazio dá 1, limite 5 dá 5, e um retângulo mortal dá 2 tanto com limite 2 quanto com limite 5. Um tabuleiro com pistas em conflito dá 0 já no `init`. O puzzle de 17 pistas feito para atrasar força bruta foi contado em 14,6 ms.
- **A unicidade é garantida.** Em 2.000 puzzles medidos (500 por nível), todos tinham `countSolutions == 1`. O meu avaliador, ao resolver cada um, chegou exatamente à `solution` devolvida.
- **A geração é determinística por semente.** Reescrevi o gerador com instrumentação, usando a mesma sequência de `Random`, e ele produziu puzzles idênticos ao `Generator` real em 2.000 de 2.000 sementes.
- **A API é pequena e o formato é simples** (`List<int>` de 81 valores). `checkShape` valida o formato nas entradas públicas. `Puzzle` é imutável. Os níveis são dados (`GenerationProfile`), e o Isolate mantém a interface livre.
- **O app trata falhas.** `StartNewGame` captura qualquer erro do gerador e devolve `Err`.

## Medições

### Tempo por puzzle (500 sementes por nível, após aquecimento)

| Nível | JIT média / p95 / p99 / máx (ms) | AOT média / p95 / p99 / máx (ms) | Celular estimado (AOT × 2–5), máx |
|---|---|---|---|
| Fácil | 0,20 / 0,26 / 0,34 / 0,35 | 0,25 / 0,29 / 0,32 / 0,34 | 1–2 ms |
| Médio | 0,26 / 0,38 / 0,53 / 0,78 | 0,32 / 0,44 / 0,66 / 1,02 | 2–5 ms |
| Difícil | 0,33 / 0,60 / 0,95 / 1,33 | 0,40 / 0,72 / 1,14 / 1,60 | 3–8 ms |
| Especialista | 2,56 / 6,99 / 12,1 / 21,3 | 3,09 / 8,68 / 14,3 / 24,4 | 50–120 ms |

O AOT saiu um pouco mais lento que o JIT aquecido, o que é comum em código de laço curto. O custo do `Isolate.run` no Android não entra na conta (ver "Não pude verificar").

**Tentativas.** Fácil e Difícil aceitaram 100% na 1ª tentativa. O Médio precisou em média de 1,04 tentativa (máximo 3), porque 19 de 519 cavadas exigiam mais que singles. O Especialista precisou em média de 2,13 (máximo 15): de 1.067 cavadas, 564 foram rejeitadas por se resolverem só com singles e 3 por sair da faixa. Nenhuma `GenerationException` em 2.000 gerações. Com aceitação de cerca de 47% por tentativa no Especialista, a chance de 100 falhas seguidas é da ordem de 0,53¹⁰⁰ ≈ 10⁻²⁸.

### Distribuição de pistas dos puzzles aceitos (n = 500 por nível)

| Nível | Faixa | Histograma (pistas: quantidade) |
|---|---|---|
| Fácil | 36–40 | 36:118 · 37:91 · 38:90 · 39:97 · 40:104 |
| Médio | 32–35 | 32:159 · 33:101 · 34:131 · 35:109 |
| Difícil | 28–31 | 28:164 · 29:96 · 30:133 · 31:107 |
| Especialista | 22–27 | **22:6** · 23:40 · 24:109 · 25:152 · 26:123 · 27:70 |

Cavando até o mínimo, sem meta (2.000 grades), a remoção assimétrica termina com média de cerca de 24,3 pistas: 22 ou menos em 3,9% dos casos, e 21 em 0,2%. Por isso 22 pistas aparecem em só 1,2% dos Especialista, embora a meta seja sorteada de forma uniforme entre 22 e 27.

### Técnica mais difícil exigida (classificador próprio, n = 500 por nível)

O classificador aplica sempre a técnica mais simples disponível. A escala aproxima a do Sudoku Explainer: hidden single no bloco 1,2; na linha ou coluna 1,5; naked single 2,3; pointing 2,6; claiming 2,8; naked pair 3,0; X-Wing 3,2; hidden pair 3,4; naked triple 3,6; Swordfish 3,8; hidden triple e Skyscraper 4,0; 2-String Kite 4,1; XY-Wing 4,2; XYZ-Wing 4,4; quads e Jellyfish 5,0–5,4; contradição de 1 nível 7,0. "Contradição de 1 nível" quer dizer: supor um dos valores de uma casa com dois candidatos, propagar singles e chegar a um absurdo. Depois de cada passo, conferi que nenhuma eliminação removeu o valor da solução.

| Técnica mais difícil | Fácil | Médio | Difícil | Especialista |
|---|---|---|---|---|
| Hidden single no bloco | **90,6%** | **67,4%** | 24,8% | — |
| Hidden single na linha ou coluna | 8,8% | 29,8% | **51,2%** | — |
| Naked single | 0,6% | 2,8% | 9,0% | — |
| Locked candidates (pointing e claiming) | — | — | 4,0% | **23,2%** |
| Pares e trincas (naked e hidden) | — | — | 1,4% | 9,4% |
| X-Wing e Swordfish | — | — | 0,2% | 0,4% |
| Skyscraper e 2-String Kite | — | — | 3,0% | 13,4% |
| XY-Wing e XYZ-Wing | — | — | 1,6% | 7,4% |
| Contradição de 1 nível (limite superior) | — | — | **4,8%** | **45,6%** |
| Além disso (tentativa mais profunda) | — | — | 0 | 0,6% |
| Nota média | 1,23 | 1,32 | 1,95 | 5,03 |
| Singles disponíveis por passo (média, p10–p90) | 12,1 (8,5–15,7) | 9,6 (6,7–12,8) | 7,0 (4,7–9,8) | 3,4 (1,9–5,0) |

Leitura:

- **Fácil e Médio diferem pouco**: os dois são essencialmente hidden singles, com 3 a 4 pistas a menos e uma folga menor no Médio. Os intervalos de singles disponíveis se sobrepõem bastante.
- **Médio e Difícil se confundem**: 85% do Difícil é só singles.
- **Difícil e Especialista se sobrepõem nos dois sentidos**: 4,8% do Difícil exige contradição, enquanto 23% do Especialista sai com pointing ou claiming.

## Problemas

**MG-01 · Alta: os níveis não diferem em dificuldade de verdade, e o critério de aceite da PRD falha.**
- Onde: `lib/domain/entities/difficulty.dart:23` (Difícil com `RequiredTechniques.any`); `generator.dart:9-18` e `rater.dart:16` (só duas classes: singles e "mais que singles").
- Evidência: a tabela acima. 85,0% do Difícil se resolve só com singles, a mesma classe do Médio. O Especialista vai de 2,6 (pointing) a 7,0 (contradição): um nível que vai de "médio para cima" a "diabólico". O Difícil tem 4,8% acima de 7,0, enquanto 23% do Especialista fica abaixo de 3,0.
- Correção: avaliar com notas por técnica e critérios por nível que não se sobrepõem (seção "Desenho proposto").

**MG-02 · Média: o Especialista quase nunca chega a 22 pistas, e a faixa sorteada é enganosa.**
- Onde: `generator.dart:125-128` e `151`.
- Evidência: só 1,2% dos aceitos têm 22 pistas. Quando a meta sorteada é 22 ou 23, a cavada para antes de chegar a ela, e o puzzle é aceito com o que sobrou. Por isso a distribuição real se concentra em 24–26. D18 já registra isso.
- Correção: aceitar a realidade e usar 23–27 (ou 22–27 sem prometer 22). Outra opção: cavar com notas, em vez de apontar uma contagem de pistas. Cavar até o mínimo e depois tentar remover pistas em pares, com nova verificação, custa mais tempo e não aumenta a dificuldade de forma confiável.

**MG-03 · Média: o Rater aceita tabuleiros inválidos.**
- Onde: `rater.dart:83` (`return !grid.contains(0);`). Nada detecta números repetidos.
- Evidência: `solvableWithSingles` devolve `true` para uma grade cheia de 5, para a solução clássica com duas casas trocadas e para uma grade parcial com conflito e duas casas vazias. Nos três casos `countSolutions` devolve 0. O gerador nunca manda grades assim ao Rater, mas a API é pública e a documentação promete "pode ser resolvido".
- Correção: chamar `Validator.isConsistent` no início e devolver `false` se houver conflito, ou documentar como pré-condição. Incluir testes.

**MG-04 · Baixa: a grade completa não é uniforme e tem viés de posição.**
- Onde: `solver.dart:85`. Partindo do tabuleiro vazio, a MRV desempata pelo menor índice, então a grade é sempre preenchida a partir do canto superior esquerdo.
- Evidência (100.000 grades, erro padrão de cerca de 0,08 ponto percentual): a taxa de banda "pura" (a mini-linha de cima de um bloco repete o conjunto de uma mini-linha do bloco vizinho) é 10,04% na banda 0, 5,72% na banda 1, 5,27% na banda 2 e 4,1–4,3% nas pilhas de colunas. Numa amostra uniforme essas seis taxas seriam iguais, porque permutar bandas e transpor preserva a distribuição.
- Correção (medida): depois do `solve`, permutar bandas, pilhas, linhas dentro da banda e colunas dentro da pilha, e transpor com probabilidade de 1/2. São cerca de 10 linhas e custam microssegundos. Com isso as taxas ficaram em 5,51–5,57% (linhas) e 5,61–5,68% (colunas), iguais dentro do ruído. O jogador não percebe o viés, mas ele vira padrão em milhares de partidas.

**MG-05 · Baixa: falta simetria, e isso é uma escolha aceitável que deve ficar registrada.**
- Onde: `generator.dart:146-161`, que remove casas uma a uma, sem par.
- Evidência (2.000 cavadas até o mínimo): com simetria rotacional de 180°, a moda vai para 28 pistas e só 2,4% chegam a 24 ou menos. 65,8% se resolvem só com singles (contra 39,6% sem simetria), e só 23,6% chegam à nota 4,2 ou mais (contra 39,7%).
- Correção: manter assimétrico, que é o que permite 22–27 e Especialista com aceitação razoável. Registrar em DECISOES. Se quiser estética, usar simetria só no Fácil e no Médio.

**MG-06 · Baixa: as validações do perfil e do `Puzzle` só existem em modo debug.**
- Onde: `generator.dart:31-33` (`assert`) e `generator.dart:63`.
- Evidência: em release, `GenerationProfile(minClues: 40, maxClues: 30)` termina num `RangeError` de `nextInt(-9)`, longe da causa. `Puzzle(givens: zeros, solution: zeros)` é aceito, e `maxAttempts: 0` lança `GenerationException` sem tentar.
- Correção: `ArgumentError` em tempo de execução, com uma fábrica `GenerationProfile.checked`, ou validar em `generate`. Em `Puzzle`, conferir `isSolved(solution)` e `matchesSolution` (ou documentar que não confere). Rejeitar `maxAttempts < 1`.

**MG-07 · Baixa: a decisão D19 subestima os tempos.**
- Onde: `docs/DECISOES.md` (D19: Especialista com média de 1 ms e máximo de 11 ms).
- Evidência: medi média de 2,56 ms e máximo de 21,3 ms em JIT, e 3,09 / 24,4 ms em AOT. Continua folgado, mas o número registrado está errado por um fator de cerca de 2,5.
- Correção: atualizar a D19 com p95 e máximo, e com o número do aparelho quando houver.

**MG-08 · Média: os testes não protegem a dificuldade nem os casos de borda.**
- `generator_test.dart:74` confere `avgMs < 1000` em JIT no PC, o que não detecta nenhuma regressão real (a média é de 0,2 a 3 ms).
- O teste de `GenerationException` (`generator_test.dart:96`) só cobre um perfil impossível. Não há teste de quantas tentativas cada nível costuma gastar.
- Não há teste do Rater com entrada em conflito (MG-03), nem de puzzle com várias soluções, nem de `countSolutions(limit: 5)` num puzzle com exatamente 2 soluções.
- A fixture `needsMoreThanSingles` exige só pointing (nota 2,6). Não há fixture para X-Wing, pares ou wings.
- Não há teste estatístico de nível, como "≥ 95% do Difícil exige nota ≥ 2,6".
- Correção: criar fixtures por técnica (uma por degrau, com a técnica esperada). Criar um teste de distribuição com cerca de 200 sementes por nível que confira a faixa de notas e um teto de tentativas (por exemplo, p99 ≤ 30). Trocar o limite de tempo por um teto de chamadas a `countSolutions`, que é determinístico.

**MG-09 · Baixa: a API é ambígua em alguns pontos.**
- `TechniqueRequirement.any` está duplicado como `RequiredTechniques` no domínio, e `any` sugere "qualquer dificuldade" quando, na prática, dá um Médio com menos pistas.
- O `Rater` responde só um booleano, e `Puzzle` não traz nota nem técnica, então o app não consegue mostrar ou registrar a dificuldade real.
- `generate` não informa quantas tentativas gastou.
- Correção: `Rating rate(List<int>)` com `score`, `hardest` e contagem por técnica. `Puzzle.rating`. `GenerationProfile` com `minScore` e `maxScore` no lugar do enum.

## Desenho proposto

### Rater por notas

1. **Estado.** `Uint16List` de 81 candidatos, mais as tabelas de pares (vizinhos de cada casa) pré-calculadas. As técnicas são funções `bool step(State)` que fazem uma colocação ou eliminação por chamada, em ordem crescente de nota. A nota do puzzle é a maior nota usada. Devolver `Rating(score, hardest, counts)`.
2. **Degraus**, com a mesma escala da tabela:
   - hidden single no bloco (1,2), na linha ou coluna (1,5), naked single (2,3);
   - pointing (2,6), claiming (2,8);
   - naked pair (3,0), X-Wing (3,2), hidden pair (3,4), naked triple (3,6), Swordfish (3,8), hidden triple (4,0);
   - Skyscraper (4,0), 2-String Kite (4,1), XY-Wing (4,2), XYZ-Wing (4,4);
   - recomendado acrescentar Simple Coloring, W-Wing e Unique Rectangle tipo 1 (4,2–4,6);
   - contradição de 1 nível em casa com dois candidatos (7,0);
   - nota 10 se travar.

   O protótipo tem cerca de 450 linhas. Uma versão com laços sobre máscaras, sem `sync*` nem `Set`, deve ficar abaixo de 200 µs por avaliação. A minha, não otimizada, leva de 0,7 a 1,4 ms (p95 de 3,7 ms no Especialista).
3. **Pré-filtro barato.** Para níveis que exigem mais que singles, rodar o `solvableWithSingles` atual antes do Rater completo. Ele descarta cerca de 50% dos candidatos a Especialista.

### Critérios por nível (sem sobreposição)

| Nível | Pistas | Nota (técnica mais difícil) | Técnicas típicas |
|---|---|---|---|
| Fácil | 36–40 | ≤ 1,2 | só hidden single no bloco |
| Médio | 30–35 | 1,5–2,3 | hidden single na linha ou coluna, naked single |
| Difícil | 26–31 | 2,6–4,1 | locked candidates, pares e trincas, X-Wing, Swordfish, Skyscraper, Kite |
| Especialista | 22–27 | 4,2–7,0 | wings, coloring, contradição de 1 nível; rejeitar > 7,0 |

### Gerador: duas estratégias medidas

Medi as duas em AOT neste PC, com 1.000 sementes por nível, usando o Rater protótipo (lento).

- **Cavada guiada (recomendada).** Sortear a meta de pistas e cavar até ela sem avaliar. A partir daí, avaliar após cada remoção que mantém a unicidade:
  - se a nota cair na faixa do nível, aceitar;
  - se ficar abaixo, continuar cavando até `minClues`;
  - se passar da faixa, recomeçar com outra solução.
- **Repetição simples.** É o desenho atual com o Rater por notas.

| Nível | Guiada: soluções (média / máx) | Guiada: ms média / p95 / p99 / máx | Repetição: tentativas (média / máx) | Repetição: ms média / p95 / máx |
|---|---|---|---|---|
| Fácil | 1,1 / 3 | 0,33 / 0,62 / 0,88 / 1,65 | 1,1 / 3 | 0,95 / 1,77 / 2,79 |
| Médio | 1,6 / 7 | 1,03 / 3,01 / 4,68 / 11,5 | 2,6 / 15 | 2,82 / 7,16 / 16,7 |
| Difícil | 4,6 / 29 | 6,26 / 20,3 / 29,9 / 50,6 | 8,1 / 58 | 11,9 / 33,0 / 89,1 |
| Especialista | 5,3 / 31 | 12,8 / 35,9 / 53,3 / 78,6 | 3,9 / 23 | 10,1 / 25,2 / 55,8 |

Nenhuma das duas falhou com até 200 soluções. As pistas aceitas pela cavada guiada foram:
- Fácil: 36:182, 37:195, 38:188, 39:199, 40:236;
- Difícil: 26:341, 27:245, 28:167, 29:125, 30:87, 31:35;
- Especialista: 22:11, 23:106, 24:200, 25:271, 26:252, 27:160.

**Orçamento.** O pior caso medido foi 89 ms (Difícil por repetição). Multiplicado por 5, dá cerca de 0,45 s no celular, dentro de 1 s mesmo com o Rater lento. Numa medição anterior, com faixas que se sobrepunham (Difícil 2,6–4,0), o pior caso por repetição chegou a 208 ms, cerca de 1,04 s × 5, o que estouraria o RNF05. A margem depende das faixas.

Para garantir o limite:
- usar a cavada guiada no Difícil e a repetição no Especialista, ou a guiada nos dois;
- dar a `generate` um prazo em tempo (por exemplo, 600 ms) e, ao estourar, devolver o melhor candidato visto (nota mais próxima da faixa) em vez de lançar exceção;
- aplicar a permutação de MG-04 em cada solução.

**Banco pré-gerado.** Não é necessário para o RNF05. Vale como plano B barato:
- um banco de cerca de 200 puzzles por nível em `assets/`, com cerca de 160 bytes cada (32 KB por nível), gerado e avaliado com o mesmo Rater por um teste ou script;
- cada partida aplica a permutação de MG-04 e uma troca aleatória de dígitos, o que dá cerca de 10⁶ variantes de cada puzzle, todas com a mesma nota;
- usar o banco só quando o prazo estourar, ou como fonte principal do Especialista, se no aparelho real o p99 passar de 300 ms.

## Não pude verificar

- **Tempo no aparelho real.** O fator de 2–5× sobre o AOT do PC é uma estimativa. Também não medi o custo de criar o Isolate (`Isolate.run`) no Android, que costuma ficar em dezenas de ms e entra no RNF05.
- **Escala do Rater.** A fração de 45,6% do Especialista em "contradição de 1 nível" é um **limite superior**. Não implementei Simple Coloring, W-Wing, Unique Rectangle nem XY-Chain, que devem resolver parte desses puzzles com nota de 4,2 a 6,5. Isso pode deslocar o limite entre Difícil e Especialista. A escala é uma aproximação do Sudoku Explainer, não foi calibrada com jogadores.
- **Uniformidade entre classes de equivalência.** A permutação corrige o viés de posição, mas não prova que a amostra é uniforme entre grades não equivalentes. Isso não afeta o jogo.
- **Como a interface trata o `Err` de `StartNewGame`.** Não segui esse caminho na camada de apresentação.
- **Cobertura de 96,8% (D20).** Não rodei `coverage`.
