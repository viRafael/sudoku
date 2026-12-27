> Documento de referência do produto. Mudanças de escopo começam aqui, antes do código.

# PRD: Sudoku pessoal

2026-12-13 · Rafael Vieira

App de Sudoku para Android, sem anúncios, sem cadastro e gratuito, feito em Flutter. A pessoa abre o app, escolhe a dificuldade e joga.

## Visão geral

O app precisa ser um Sudoku simples, rápido e sem distrações. O resultado esperado é um APK instalável no celular, que a pessoa usa sem cadastro, sem anúncios e sem pagar nada.

O app substitui os problemas que motivaram o projeto: anúncios em toda etapa, cadastro obrigatório, cobrança para desbloquear recursos, dicas limitadas, níveis repetitivos, gamificação excessiva, vários modos de jogo e carregamento lento.

## Escopo

**Entra na v1**
- Um único tipo de tabuleiro: Sudoku clássico 9×9
- Quatro níveis: Fácil, Médio, Difícil e Especialista
- Lápis e borracha para anotações
- Dicas sem limite de uso
- Desfazer e refazer sem limite
- Destaques de linha, coluna, bloco e números iguais
- Ocultar números completos no teclado (configurável)
- Cronômetro opcional, visível por padrão
- Partida salva automaticamente
- Pausa, com o tabuleiro esmaecido
- Configurações: idioma, tema, erros, cronômetro, ocultar números, vibração e som
- Tema claro e escuro, com paleta definida no Design System
- Idiomas: inglês e português do Brasil

**Entra na v1.2.0** (detalhes no [plano](PLANO_1.2.0.md))
- Estatísticas discretas: por nível, partidas concluídas, melhor tempo e tempo médio. Só no aparelho
- Desafio diário: um tabuleiro de cada nível por dia, com um calendário sem cobrança
- Duelo: duas pessoas resolvem o mesmo tabuleiro e comparam o tempo, por QR code ou código de texto, sem conta e sem internet

**Entra na v1.3.0**
- Treino de técnica: a pessoa escolhe uma técnica, vê uma explicação curta com exemplo e resolve um tabuleiro que precisa dela. Tudo liberado desde o início, sem progresso

**Entra na v1.4.0**
- Mini 6×6: números de 1 a 6, em blocos de 2 linhas por 3 colunas
- Diagonal (Sudoku X): 9×9 em que as duas diagonais também não repetem números

**Depois da v1.4.0** (só registrado, nada implementado)
- Killer: sem data

**Continua fora**
- Multiplayer pela internet ou ao vivo, contas e sincronização em nuvem
- Ranking, conquistas, pontos, moedas, sequências de dias e notificações
- Outros modos extras (Samurai etc.)
- Versão para computador ou iPhone
- Anúncios em qualquer forma

## Fluxos principais
- **Abrir o app.** A tela inicial mostra direto os quatro níveis.
- **Começar uma partida.** A pessoa toca em um nível, e o app gera um puzzle com solução única.
- **Jogar.** A pessoa seleciona células, insere números, usa lápis e borracha, pede dicas e desfaz ações.
- **Pausar.** Ao sair do app, a partida pausa e é salva.
- **Continuar.** Ao reabrir o app, a partida em andamento retoma de onde parou.
- **Terminar.** Ao completar o tabuleiro, a tela mostra o tempo e a opção de nova partida.
- **Configurar.** Pelo menu de configurações, a pessoa ajusta idioma, tema, destaques (erros, números iguais, linha, coluna e bloco), cronômetro, ocultar números e vibração.

## Requisitos funcionais

| ID | Requisito | Prioridade |
|---|---|---|
| RF01 | Tela inicial com a escolha de dificuldade, sem menus intermediários | Essencial |
| RF02 | Quatro níveis (Fácil, Médio, Difícil, Especialista), com puzzle de solução única por partida | Essencial |
| RF03 | Tabuleiro 9×9 com números iniciais fixos | Essencial |
| RF04 | Selecionar célula e inserir número pelo teclado na tela, em modo caneta | Essencial |
| RF05 | Apagar qualquer número, definitivo ou de rascunho, para digitar de novo | Essencial |
| RF06 | Desfazer e refazer ações sem limite | Essencial |
| RF07 | Destacar linha, coluna e bloco 3×3 da célula selecionada, mesmo vazia (configurável) | Essencial |
| RF07a | Ao selecionar um número, destacar todas as suas ocorrências no tabuleiro (configurável) | Essencial |
| RF07b | Ocultar a tecla de um número quando os nove já estiverem corretamente colocados (configurável) | Importante |
| RF08 | Dica sem limite de uso, em três camadas: onde olhar, por que funciona e o número, que pode ser visto desde o início. Nas configurações, a dica pode ser direta e só colocar o número | Essencial |
| RF09 | Modo rascunho: adicionar e remover candidatos, até os nove números, em cada célula | Essencial |
| RF09b | Preencher de uma vez as anotações de todas as células vazias, com os números que ainda não aparecem na linha, coluna ou bloco. É um passo só de desfazer | Importante |
| RF09a | Borracha: apagar o número ou o rascunho de uma célula | Essencial |
| RF10 | Avisar cada erro, contabilizá-lo, sem limite, e mostrar a cor de erro na célula (cor configurável) | Essencial |
| RF11 | Cronômetro opcional, visível por padrão, pausado ao sair do app | Importante |
| RF12 | Salvar a partida automaticamente, retomada por botão na tela inicial (a confirmar) | Essencial |
| RF13 | Tela de conclusão com tempo e opção de nova partida | Essencial |
| RF14 | Nenhuma pontuação, moeda, conquista, ranking ou sequência. O contador de erros e as estatísticas são apenas informativos | Essencial |
| RF15 | Configurações: idioma, tema, destaques (erros, números iguais, linha, coluna e bloco), cronômetro, ocultar números, vibração e som | Importante |
| RF16 | Ao escolher um nível com partida salva, pedir confirmação e apagar a partida anterior | Essencial |
| RF17 | Interface em português e inglês, com detecção do idioma do celular | Essencial |
| RF18 | Estatísticas por nível: partidas concluídas, melhor tempo e tempo médio. Partida com dica conta como concluída, mas fica fora dos tempos. Vistas só quando a pessoa procura | Importante |
| RF19 | Desafio diário: um tabuleiro de cada nível por data, igual para quem tem a mesma versão do app. Dias passados podem ser jogados, a partir do mês do lançamento. Não apaga a partida normal | Importante |
| RF20 | Duelo por QR code ou código de texto, sem dicas e sem pausa, com uma tentativa por convite e aviso de erro sempre ligado. Vence o menor tempo; erros aparecem, mas não somam tempo. Encerra como desistência 24 horas depois do início | Importante |
| RF21 | Outros modos: um botão na tela inicial leva a eles, e o clássico continua a um toque. Cada modo salva em arquivo próprio e não apaga outra partida | Importante |
| RF22 | Treino de técnica: 17 técnicas, todas as que o motor conhece menos a contradição. O tabuleiro não se resolve sem a escolhida e começa quando ela é o próximo passo. As dicas funcionam normalmente. Não conta nas estatísticas | Importante |
| RF23 | Mini 6×6, só com os níveis que fazem sentido num tabuleiro pequeno. Solução única, sem tentativa e erro, com dicas que explicam | Importante |
| RF24 | Diagonal: as duas diagonais aparecem traçadas no tabuleiro, sem depender só da cor. Solução única, sem tentativa e erro, com dicas que explicam | Importante |
| RF25 | Mini e diagonal têm estatísticas próprias, separadas das do clássico. Duelo e diário continuam só no clássico | Importante |

## Regras do jogo

**Geração de puzzles.** Cada partida gera um tabuleiro com solução única. A dificuldade vem da quantidade de pistas iniciais e das técnicas necessárias. Faixas propostas, a validar em testes: Fácil, 36 a 40 pistas; Médio, 32 a 35; Difícil, 28 a 31; Especialista, 22 a 27.

**Validação.** Ao completar o tabuleiro, o app confere se cada linha, coluna e bloco 3×3 tem os números de 1 a 9 sem repetição.

**Modo caneta e modo rascunho.** Os dois modos têm funções diferentes:
- **Caneta:** o número inserido é definitivo. Se estiver errado, o erro é avisado, contabilizado e a célula fica com a cor de erro. O jogador pode apagar e digitar de novo, sem limite de erros.
- **Rascunho (lápis):** toques adicionam ou removem candidatos. Qualquer célula pode receber os nove números como rascunho.
- Ao digitar um número definitivo em uma célula com rascunho, o número sobrescreve o rascunho.

Não existe número provisório: todo número inserido é definitivo, e o rascunho é só anotação.

**Número primeiro (opcional).** Nas configurações, a pessoa pode inverter a ordem: a tecla prende um número e cada toque numa célula vazia o coloca ali, com a caneta ou o lápis. Vem desligado.

**Borracha.** Apaga o número de uma célula, seja definitivo ou de rascunho, para que o jogador possa digitar de novo. Os erros já contabilizados continuam contando.

**Destaques.** Selecionar um número, em uma célula ou na tecla, destaca todas as suas ocorrências no tabuleiro (RF07a). O destaque dura enquanto o número estiver selecionado: uma célula vazia não destaca número nenhum. Uma opção, desligada por padrão, marca números repetidos na mesma linha, coluna ou bloco sem comparar com a solução. Os destaques de números iguais e de linha, coluna e bloco podem ser desligados, cada um em separado, nas configurações.

**Teclado.** Com a opção de ocultar números completos ligada, a tecla de um número some quando nove células com esse número estão corretamente preenchidas. A contagem considera apenas números corretos.

**Erros.** Cada número errado é avisado, contabilizado e fica com a cor de erro. Não há limite de erros, e a partida não termina por isso. A cor de erro pode ser desligada nas configurações, mas a contagem continua.

## Requisitos não funcionais

| ID | Requisito | Critério de verificação |
|---|---|---|
| RNF01 | Sem anúncios e sem SDKs de publicidade ou analytics | Dependências do projeto revisadas antes de cada release |
| RNF02 | Sem cadastro, login ou conta | Nenhuma tela ou campo de identificação no app |
| RNF03 | Funciona offline | Partida completa sem conexão de rede |
| RNF04 | Gratuito, sem compras no app | Nenhum fluxo de pagamento no código |
| RNF05 | Abrir em menos de 2 s em aparelho intermediário; gerar puzzle em menos de 1 s, sem travar a tela | Medido em aparelho real, a validar |
| RNF06 | APK o mais leve possível | Tamanho medido no primeiro build; alvo a definir |
| RNF07 | Nenhum dado sai do aparelho | Permissão de internet ausente no manifesto |
| RNF08 | Acessibilidade básica: contraste, áreas de toque grandes e fonte do sistema | Revisão visual e teste com fonte ampliada |
| RNF09 | Tudo acessível em poucos toques, sem menus aninhados | Revisão de fluxos |
| RNF10 | Textos prontos para inglês e português do Brasil | Nenhum texto fixo no código |
| RNF11 | Android 8 (API 26) ou superior | Build testado nessa versão |
| RNF12 | Imagens da câmera nunca são salvas nem saem do aparelho, e o app instala em aparelhos sem câmera | Revisão do código e permissões do pacote |

## Telas
- **Tela inicial.** Logo discreto, os quatro níveis em botões grandes no fundo da tela e acesso às configurações. Se houver partida salva, a opção de continuar aparece em destaque.
- **Tela de jogo.** Tabuleiro 9×9, teclado numérico, botões de lápis, borracha, dica, desfazer e refazer, e o cronômetro quando ativo.
- **Tela de conclusão.** Tempo da partida, uma miniatura do tabuleiro resolvido e botões de nova partida e de voltar à tela inicial.
- **Estatísticas.** Aberta por um ícone na tela inicial. Totais por nível, sem gráficos nem comparações.
- **Configurações.** Idioma, tema, cores do papel de parede (opcional, Android 12 ou mais novo), destaques (erros, números iguais, linha, coluna e bloco), cronômetro, ocultar números completos, vibração e som.

Sem menus laterais, abas ou telas intermediárias.

## Arquitetura

A arquitetura segue Clean Architecture simplificada, com as dependências apontando sempre para dentro: a apresentação depende do domínio, e o domínio não depende de nada do Flutter. O motor de Sudoku fica num pacote Dart puro, separado do app. Os princípios de Clean Code e SOLID orientam as decisões abaixo.

### Camadas

| Camada | Responsabilidade | Depende de | Pode importar Flutter |
|---|---|---|---|
| Apresentação (presentation) | Telas, widgets, controladores de estado e tradução do estado para a interface | Domínio | Sim |
| Domínio (domain) | Entidades, regras, casos de uso e interfaces de repositório | Nada (Dart puro) | Não |
| Dados (data) | Implementações dos repositórios e persistência local | Domínio | Apenas plugins de armazenamento |
| Motor (packages/sudoku_engine) | Gerador, solucionador e validação de puzzles | Nada (Dart puro) | Não |

### Estrutura de pastas

### Modelo de domínio
- **Board:** 81 células imutáveis, com acesso por linha, coluna e bloco.
- **Cell:** valor, indicação de número fixo, números de lápis (candidatos) e se o número é provisório ou definitivo.
- **Difficulty:** enum com o perfil de cada nível (faixa de pistas e técnicas exigidas), tratado como dado.
- **GameSession:** tabuleiro, solução, nível, tempo acumulado, estado de pausa e pilha de desfazer.
- **Settings:** idioma, tema, destaques (erros, números iguais, linha, coluna e bloco), cronômetro, ocultar números completos, vibração e som.

Todas as entidades são imutáveis e alteradas por copyWith. Isso simplifica desfazer e refazer, facilita os testes e evita estados inconsistentes.

### Casos de uso

Cada caso de uso tem uma única responsabilidade e uma classe própria:
- StartNewGame, ResumeSavedGame
- PlaceNumber, EraseEntry, ToggleNote
- UndoMove, RedoMove
- RequestHint: preenche a célula selecionada com o valor da solução, como número definitivo
- PauseGame, ResumeGame
- SaveGame, CompleteGame
- UpdateSettings

### Motor de Sudoku
- **Solver:** backtracking com máscaras de bits para os candidatos de cada linha, coluna e bloco. Conta soluções até duas, para decidir se o puzzle é único.
- **Gerador:** cria uma solução completa e remove pistas em ordem aleatória, mantendo a solução única e a faixa de pistas do nível escolhido.
- **Execução:** o gerador roda com Isolate.run, para que a tela não trave (RNF05).

### Estado e fluxo de dados
- Um controlador de partida (Riverpod Notifier) guarda a GameSession. Os widgets apenas leem o estado e chamam casos de uso pelo controlador.
- O cronômetro é calculado a partir do tempo acumulado e do instante de início, sem somar erros de tick a tick.
- O salvamento acontece após cada ação, com um intervalo curto para agrupar ações seguidas, e quando o app vai para segundo plano. Nesse momento a partida também pausa.
- **Desfazer e refazer:** pilha de estados imutáveis (snapshots). Sem limite de uso, como pede o RF06. Em 81 células, o consumo de memória é pequeno.

### Apresentação
- **Tabuleiro:** desenhado com CustomPainter, que controla as linhas grossas e os destaques com precisão. O toque é convertido em índice da célula por cálculo de posição.
- **Teclado e barra de ações:** widgets sem estado, que recebem dados prontos e emitem eventos.
- **Tema:** os tokens do Design System ficam em uma classe de tema (ThemeExtension), a única fonte de cores, espaçamentos e raios.
- **Localização:** textos em arquivos ARB, com inglês como modelo e português do Brasil. O idioma do celular define o padrão, e a troca nas configurações sobrescreve.

### Persistência
- **Configurações:** shared_preferences.
- **Partida salva:** um único arquivo JSON no diretório de documentos do app, com versão do esquema para migrações futuras. Se o arquivo estiver corrompido, ele é guardado à parte e o app inicia sem partida salva.
- **Estatísticas, desafio diário e duelo:** cada um em arquivo próprio, para um problema num deles não afetar os outros nem a partida.

### Erros e robustez
- Os repositórios retornam resultados tipados, e exceções de I/O não chegam à interface.
- Falha ao carregar: o app inicia sem partida salva.
- Falha ao gravar: registrada localmente e repetida na próxima ação.

### Aplicação dos princípios SOLID
- **S (responsabilidade única):** cada caso de uso faz uma coisa. O tabuleiro não conhece persistência, e o controlador apenas orquestra.
- **O (aberto/fechado):** os níveis são dados (Difficulty). Um novo nível ou modo é um novo perfil, sem alterar o gerador.
- **L (substituição de Liskov):** qualquer implementação de repositório pode substituir outra, inclusive a falsa usada nos testes.
- **I (segregação de interfaces):** interfaces pequenas e específicas: GameRepository, SettingsRepository, PuzzleGenerator.
- **D (inversão de dependência):** os casos de uso dependem de interfaces. As implementações são injetadas pelos provedores do Riverpod, na camada app.

### Decisões de arquitetura

| Decisão | Escolha | Motivo | Alternativa descartada |
|---|---|---|---|
| Gerenciamento de estado | Riverpod | Menos cerimônia, injeção e testes nativos | BLoC: mais código para um app pequeno |
| Partida salva | JSON em arquivo | Um único registro, sem esquema de banco | Hive, Isar, SQLite: complexidade desnecessária |
| Configurações | shared_preferences | Padrão para pares chave-valor | Banco de dados |
| Geração de puzzles | Isolate.run | Não trava a interface | Thread principal |
| Desfazer | Snapshots imutáveis | Simples e correto | Comandos inversos: mais código e mais erros |
| Tabuleiro | CustomPainter | Controle das linhas grossas e desempenho | 81 widgets: mais caro e difícil de alinhar |
| Navegação | go_router | Rotas declarativas | Navigator 1.0 |
| Rede | Nenhuma | Privacidade e RNF03 | Sincronização: fora do escopo da v1 |

### Qualidade e entrega
- **Testes:** unitários no motor (solução única, faixas por nível), testes de casos de uso com repositórios falsos, testes de widget do tabuleiro e um teste de fluxo completo: iniciar, jogar e concluir.
- **Cobertura:** meta de 90% no motor e no domínio, a validar.
- **Análise estática:** regras estritas de lint e dart format no CI.
- **CI com GitHub Actions:** análise, testes e build do APK. Uma tag de versão gera a release e o AAB.
- **Assinatura:** a keystore fica nos Secrets do GitHub, nunca no repositório.

## Critérios de aceite
- Abrir o app mostra direto a escolha de dificuldade.
- Cada nível gera um puzzle com solução única, e os quatro níveis diferem em dificuldade.
- Um número definitivo não pode ser apagado, e um número do modo lápis pode.
- Selecionar um número destaca todas as suas ocorrências.
- Com a opção ligada, a tecla de um número some depois de nove acertos, e volta a aparecer se um deles for apagado.
- Dicas funcionam sem limite.
- A partida sobrevive a fechar e reabrir o app.
- O app funciona sem internet.
- Nenhum anúncio, tela de cadastro ou compra aparece em nenhum fluxo.
- O app abre em português em celular com idioma português e em inglês nos demais, com troca nas configurações.
- O APK instala em Android 8 ou superior.

## Premissas, riscos e pontos em aberto

**Premissas**
- Flutter com Dart, sem backend.
- Repositório público no GitHub, com build do APK por GitHub Actions a cada release.
- Identificador do app (applicationId) definido no início, pois não muda depois de publicado.
- Chave de assinatura guardada fora do repositório, com cópia de segurança.
- Gera APK para instalação direta e AAB para a Play Store, caso publique depois.

**Riscos**
- Geração de puzzles com solução única pode ser lenta em Especialista. Mitigação: testar cedo e, se preciso, usar um banco de puzzles pré-gerados.
- Metas de desempenho (RNF05) dependem do aparelho de teste. Mitigação: medir no primeiro build.

**Pontos em aberto**

**Decisões registradas**
- **Número errado:** pode ser apagado e digitado de novo. Erros são contabilizados, sem limite.
- **Rascunho:** não há número provisório. Digitar um definitivo sobrescreve o rascunho.
- **Escolher nível com partida salva:** pede confirmação e apaga a partida anterior.
- **Vibração e som:** entram na v1.
- **Backup automático do Android:** desativado, pela recomendação técnica, para não enviar a partida à nuvem.
- **Idioma:** português e inglês na v1, com detecção do idioma do celular.
- **Tema escuro:** entra na v1, com paleta definida no Design System.
- **Pausa:** o tabuleiro fica esmaecido, sem ser ocultado.
- **Seletor de modo:** aparece só quando houver mais de um modo ativo.
- **Dicas e desfazer:** sem limite de uso na v1.

**Pendências**
- **Retomada:** decidido. Ao abrir o app com partida salva, a tela inicial mostra o botão "Continuar". Não há retomada automática.
- **Orientação:** decidido. O app fica travado em retrato, sempre na vertical.
- **Contador de erros:** recomendação de mostrar na tela de jogo, ao lado do cronômetro. Aguardando confirmação.
- **Nome do app:** decidido. O nome é "Sudoku".
- **Dica e falhas de geração:** casos de borda e estados de erro ainda sem definição.
