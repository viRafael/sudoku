# Relatório consolidado das avaliações

Seis avaliadores, cada um com uma persona, revisaram o app em sequência e de forma independente (nenhum leu o relatório dos outros). Usaram as capturas reais de todas as telas (`tool/screenshots`), o código, testes temporários e medições próprias. Nenhum rodou o app num aparelho.

| # | Persona | Relatório | Nota |
|---|---|---|---|
| 1 | Usuário novo (joga em revista, nunca usou app) | [01-novo-usuario.md](01-novo-usuario.md) | 7/10 |
| 2 | Jogador experiente (Especialista todo dia) | [02-jogador-experiente.md](02-jogador-experiente.md) | 6/10 |
| 3 | Designer de produto | [03-designer.md](03-designer.md) | 7/10 |
| 4 | Arquiteto de software | [04-arquiteto.md](04-arquiteto.md) | 7/10 |
| 5 | Especialista em algoritmos de sudoku (motor gerador) | [05-motor-gerador.md](05-motor-gerador.md) | 6/10 |
| 6 | QA e acessibilidade | [06-qa-acessibilidade.md](06-qa-acessibilidade.md) | 6,5/10 |

**Média: 6,6/10.** Todos elogiam a base: o app é limpo, honesto (sem anúncio, dica sem limite), as camadas estão bem separadas, o solver está correto e o CI é sério. Os pontos fracos se concentram em cinco temas. Quatro deles foram encontrados por mais de uma persona sem combinação prévia, o que reforça a prioridade.

## Temas principais

### 1. A partida pode se perder (arquiteto; QA confirmou partes)
- Duas gravações ao mesmo tempo usam o mesmo `.tmp`. O arquivo sai corrompido (30 de 30 rodadas no teste) e, na abertura seguinte, o app o apaga com a partida junto (**AR-01**).
- Concluir com uma gravação em andamento faz "Continuar" voltar (**AR-02**).
- Uma falha de leitura apaga o arquivo em vez de guardá-lo (**AR-03**).
- Um arquivo incoerente (pista diferente da solução) gera uma partida impossível de concluir (**AR-04 = QA-09**).

### 2. Os níveis não são honestos (jogador experiente e especialista no motor, com medições independentes)
- 79–85% do Difícil se resolve só com singles, como o Médio (**JE-02 = MG-01**).
- O Especialista vai de "um pointing" a "exige contradição" (**JE-03**).
- O Médio joga igual ao Fácil (**JE-04**).
- O Especialista quase nunca chega a 22 pistas (**MG-02**).
- Causa comum: o `Rater` só distingue "singles" de "mais que singles". A correção proposta (rater por notas e cavada guiada) foi medida: pior caso de 79 ms no PC, cerca de 0,4 s no celular.

### 3. Pistas, números do jogador e erros se confundem no tabuleiro (as três personas de uso)
- Pistas e números do jogador têm a mesma cor, só o peso muda (**NU-02 = DS-03 = JE-09**).
- No tema escuro, o erro na célula selecionada fica com contraste de 1,43:1 (**DS-02 = QA-03**).
- O destaque de números iguais, em salmão ou vermelho, parece marcar erro (**NU-01**). Esse destaque e o de linha, coluna e bloco têm contraste baixo (**DS-12, QA-12**).
- Os rascunhos não acompanham o número destacado (**JE-06**), e o destaque some ou fica errado ao tocar numa célula vazia ou apagar (**JE-05, QA-14**).

### 4. O jogo dá pouco retorno (usuário novo, jogador experiente, QA)
- Colocar um número não limpa os rascunhos dos vizinhos (**JE-01**, também em "Ideias" do usuário novo).
- Toques ignorados não avisam e ainda vibram como aceitos (**NU-04**).
- O modo lápis só aparece no botão (**NU-05, JE-07**), e a borracha é um ícone de backspace sem nome (**NU-06**).
- Nada diz o que fazer na primeira partida (**NU-03**).
- A dica pula de célula sem avisar (**NU-12 = QA-02**) e, sem seleção, revela a primeira célula em ordem de leitura em vez de um passo dedutível (**JE-10**).
- Com o destaque de erros desligado, o erro continua sendo denunciado (contador vermelho, vibração) (**JE-08 = DS-10 = NU-11**).
- Para o TalkBack, nada é anunciado (erro, dica, pausa, conclusão), e o tabuleiro tem um nó sem rótulo (**QA-01, QA-05, QA-06, QA-13**).

### 5. Acabamento visual (designer, usuário novo, QA)
- As chaves das Configurações ficam no meio da linha (**DS-01 = NU-08**). Foi regressão da correção de fonte ampliada.
- Há um espaço morto entre a barra de ações e o teclado (**DS-07 = JE-14 = NU-09**).
- No tema escuro, a elevação fica invertida (**DS-06**).
- Não há estado de carregamento, e a falha na tela de conclusão não oferece "Tentar de novo" (**DS-04, DS-05 = QA-15**).
- Com fonte grande, a barra de ações corta os rótulos (**DS-09 = NU-10 = QA-11**).
- O menu ⋯ tem um item só (**DS-13 = NU-15**).
- O seletor de tema tem 40 dp de altura (**DS-14 = QA-04**).
- Há textos estranhos: "A partida Médio", "Feedback", "puzzle" (**DS-16 = NU-13**).

## Bugs pontuais de ciclo de vida (arquiteto e QA)
- Ir para segundo plano durante a geração faz a partida nascer correndo (**AR-08 = QA-07**).
- Voltar de segundo plano pelas Configurações retoma sozinho (**QA-08**).
- `resume()` zera o tempo se chamado com o jogo correndo (**AR-09**).
- Dois toques em "Nova partida" geram duas partidas (**QA-10**).

## O que foi aplicado

Prioridade: perda de dados > honestidade do jogo > legibilidade > retorno > acabamento. Sugestões que contrariam a PRD não foram aplicadas e estão listadas no fim. O que mudou e por quê está em [DECISOES.md](../DECISOES.md), nas decisões D76 em diante.

O status de cada item está na tabela a seguir (✅ aplicado, ⏭️ adiado, ⛔ não aplicado por contrariar a PRD ou o design aprovado).

| Achados | Status | O que foi feito |
|---|---|---|
| AR-01, AR-02, AR-12 | ✅ | Fila única de gravação, `.tmp` único, testes de concorrência (D76) |
| AR-03 | ✅ | Arquivo ilegível guardado à parte (D77) |
| AR-04, QA-09 | ✅ | Invariantes conferidas na leitura (D77) |
| AR-08, QA-07, QA-08, AR-09, QA-10, AR-13 | ✅ | D89 |
| MG-01–MG-08, JE-02–JE-04 | ✅ | Rater por técnicas, cavada guiada, níveis sem sobreposição (D78, D79) |
| JE-01 | ✅ | D82 |
| JE-05, JE-06, QA-14, NU-01, DS-12 | ✅ | D81, D82 |
| NU-02, DS-03, JE-09, DS-02, QA-03 | ✅ | D81 |
| DS-06 | ✅ | D81 |
| DS-01, NU-08 | ✅ | D90 |
| DS-07, JE-14, NU-09, NU-03 | ✅ | D84, D90 |
| NU-04, NU-05, NU-06, JE-07, NU-07 | ✅ | D84; rascunhos de 13 px |
| JE-08, DS-10, NU-11 | ✅ | D80 (com o destaque ligado, o contador continua, como manda o RF10) |
| JE-10, JE-11, JE-12, NU-12, QA-02 | ✅ | D83, D85 |
| QA-01, QA-05, QA-06, QA-13 | ✅ | D85 (navegação por linha ou bloco adiada) |
| DS-04, DS-05, QA-15 | ✅ | D90 |
| DS-08, DS-09, NU-10, QA-11, DS-13, NU-15, DS-14, QA-04 | ✅ | D90 |
| DS-16, NU-13, DS-15, NU-14 | ✅ | D91 (o botão de descarte mantém o destaque, com texto que diz o resultado) |
| AR-06 | ✅ | D88 |
| AR-10, AR-11 | ✅ | D86, D87 |
| AR-05 | ⏭️ | D92 |
| AR-07, DS-17, QA-12 | ⏭️ | D92 (QA-12 melhorou: linhas finas e destaques mais fortes, mas sem chegar a 3:1) |
| JE-13, estatísticas, tutorial | ⛔ | Contrariam a PRD (D92) |
