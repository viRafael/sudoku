# Sudoku

[![CI](https://github.com/viRafael/sudoku/actions/workflows/ci.yml/badge.svg)](https://github.com/viRafael/sudoku/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/viRafael/sudoku?label=vers%C3%A3o)](https://github.com/viRafael/sudoku/releases/latest)
[![Licença: MIT](https://img.shields.io/badge/licen%C3%A7a-MIT-blue.svg)](LICENSE)

Sudoku clássico 9×9 para Android, feito em Flutter. Sem anúncios, sem login, sem
analytics, sem compras e sem rede: o app nem pede a permissão de internet.

- Quatro níveis (Fácil, Médio, Difícil e Especialista), sempre com solução
  única. O nível vem das técnicas que o puzzle exige, não só do número de pistas.
- Anotações a lápis, borracha, dicas e desfazer/refazer sem limite.
- Colocar um número limpa as anotações dele na linha, na coluna e no bloco.
- Dicas que ensinam: onde olhar, por que funciona e, por fim, o número. Também
  dá para pedir só o número.
- Ajudas opcionais: destacar números iguais ou repetidos e escolher o número
  antes das casas.
- Desafio diário: um tabuleiro de cada nível por dia, num calendário simples.
- Duelo: duas pessoas resolvem o mesmo tabuleiro e comparam o tempo, trocando um
  QR code ou um código por mensagem. Sem conta e sem internet no app.
- Treino de técnica: um tabuleiro que não se resolve sem a técnica escolhida, com
  explicação e exemplo.
- Mini 6×6 e diagonal (Sudoku X), com dicas e estatísticas próprias.
- A partida é salva sozinha. Tema claro e escuro, português e inglês.
- Pensado para leitor de tela (TalkBack) e fonte grande.

<p>
  <img src="docs/screenshots/home_light.png" width="200" alt="Tela inicial com os quatro níveis">
  <img src="docs/screenshots/game_light.png" width="200" alt="Partida em andamento">
  <img src="docs/screenshots/game_dark.png" width="200" alt="Partida no tema escuro">
</p>
<p>
  <img src="docs/screenshots/pause_light.png" width="200" alt="Partida pausada">
  <img src="docs/screenshots/done_light.png" width="200" alt="Tela de conclusão">
  <img src="docs/screenshots/settings_light.png" width="200" alt="Configurações">
</p>

## Baixar e instalar

O app não está na Play Store. Ele é distribuído como APK na página de
[**releases**](https://github.com/viRafael/sudoku/releases/latest). Precisa de
Android 8.0 ou mais novo.

### Qual arquivo baixar

| Arquivo | Para quem |
|---|---|
| `sudoku-X.Y.Z-arm64-v8a.apk` | **Quase todo mundo.** Celulares de 64 bits, que são a grande maioria hoje |
| `sudoku-X.Y.Z-armeabi-v7a.apk` | Celulares antigos de 32 bits. Use este só se o outro disser que o app não é compatível |
| `sudoku-X.Y.Z.aab` | Não serve para instalar no celular. É o pacote para lojas como a Play Store |

### Passo a passo

1. No celular, abra a [última release](https://github.com/viRafael/sudoku/releases/latest)
   e, na seção **Assets**, toque no APK `arm64-v8a` para baixar.
2. Abra o arquivo baixado, pela notificação do download ou pelo app
   **Arquivos**.
3. Na primeira vez, o Android avisa que o navegador não tem permissão para
   instalar apps. Toque em **Configurações**, ative **Permitir desta fonte** e
   volte.
4. Toque em **Instalar**.
5. Se o Play Protect avisar que não conhece o app, toque em **Mais detalhes** e
   depois em **Instalar mesmo assim**. Esse aviso aparece para qualquer app de
   fora da Play Store.

Depois de instalar, você pode desativar de novo a permissão do passo 3.

### Atualizar

Baixe o APK da versão nova e instale por cima, do mesmo jeito. As partidas
salvas, as estatísticas e as configurações continuam. Use sempre o mesmo tipo de arquivo: um celular com o
`arm64-v8a` instalado não aceita o `armeabi-v7a` por cima.

Desinstalar o app apaga as partidas salvas e as estatísticas. Os dados não vão para o backup na
nuvem, de propósito.

## Privacidade

Nada sai do celular. O app não tem permissão de internet (o CI confere isso em
cada build), não usa analytics e fica fora do backup do Google. As partidas e
as estatísticas são guardadas em arquivos dentro da área privada do app.

## Contribuir

Correções, ideias e pull requests são bem-vindos. O
[guia de contribuição](CONTRIBUTING.md) explica como preparar o ambiente, como o
código está organizado, como rodar os testes e o que já está na lista de ideias.

Para relatar um bug ou sugerir algo, abra uma
[issue](https://github.com/viRafael/sudoku/issues). Num bug, diga o modelo do
celular, a versão do Android e o que você fez até o problema aparecer.

Resumo para quem já conhece Flutter (3.50.3 stable):

```bash
flutter pub get
flutter analyze --fatal-infos
flutter test
flutter run
```

## Documentação

- [CONTRIBUTING.md](CONTRIBUTING.md): ambiente, arquitetura, convenções, testes e releases.
- [docs/PRD.md](docs/PRD.md): o que o app deve e não deve fazer (requisitos e escopo).
- [docs/DECISOES.md](docs/DECISOES.md): as decisões de implementação, com o motivo de cada uma.
- [packages/sudoku_engine](packages/sudoku_engine/README.md): o motor que gera,
  resolve e classifica os puzzles.

## Licença

[MIT](LICENSE). Você pode usar, copiar, modificar e distribuir o código, inclusive
em projetos comerciais, desde que mantenha o aviso de copyright e a licença. O
software vem sem garantia.
