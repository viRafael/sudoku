# Preparo para a Play Store

Revisão de 26/12/2026. Nenhuma conta foi criada e nada foi publicado.

- [Textos da loja](textos.md): nomes, descrições e respostas dos formulários
- Política de privacidade: [português](privacidade.pt.md) e [inglês](privacidade.en.md)
- [Imagens](imagens): ícone, destaque e capturas (geradas por `tool/store/build.sh`)
- [Cópia da chave](chave.md)
- [Roteiro no Galaxy A34](roteiro-a34.md)

## Pronto

| Item | Situação |
|---|---|
| ID | `io.github.virafael.sudoku`, definitivo |
| SDK de destino | 36, o exigido. O CI reprova se diminuir |
| Permissões | Nenhuma pedida ao usuário, e sem internet. O CI confere |
| AAB assinado | Sai no release. O release confere que não é a chave de debug |
| `versionCode` | Crescente e igual ao do APK arm64, para a loja poder atualizar quem veio do GitHub |
| Chave oficial | O build de release falha sem ela |
| Apps de teste | O pacote oficial é recusado se tiver algo deles |
| Páginas de 16 KB | O verificador confere cada biblioteca de 64 bits |
| Licenças | Em Configurações > Sobre |
| Ícone, destaque e capturas | Nos tamanhos pedidos, em português e inglês |
| Textos | Escritos, para revisão |
| Atualização da v1.0.1 | Testada no emulador (Android 14), com a mesma chave nas duas: partida, histórico e configurações mantidos, no Fácil e no Especialista. A partida antiga de Especialista foi resolvida até o fim com 55 dicas |

As conferências do `release.yml` só rodam numa tag, então as novas (AAB sem chave
de debug, `versionCode` e pacote oficial) ainda não foram executadas ali. O
verificador do pacote já roda no CI, com o APK.

## Falta

1. **Privacidade dentro do app.** O Google exige o link na loja e também um link
   ou texto no app, mesmo sem coletar dados. O texto depende da revisão e do
   contato. A tela em Configurações > Sobre, que funcione sem internet, já foi
   aprovada.
2. **Hospedar a política.** Precisa ser uma página pública, sem bloqueio por país
   e que não seja PDF. O GitHub Pages foi aprovado; publicar só depois do texto.
3. **Registro do app fora da loja** (veja abaixo). Exige um APK assinado com a
   chave oficial e um arquivo que o Play Console fornece.
4. **APK oficial de teste**, para instalar por cima da v1.0.1 antes da tag. Veja o
   [plano](apk-oficial.md).

## Tarefa futura, fora da v1.1.0

- **Telas grandes e giro, em 2027.** A partir de abril, jogos novos e atualizações
  precisam de 3 capturas em dobrável. A partir de agosto, precisam girar e
  redimensionar em telas grandes, e hoje o app só abre em pé. Não achei exceção
  para jogos só de celular.

## Só você pode fazer

1. Achar a chave, fazer as cópias e testá-las.
2. Escolher o contato de privacidade e o e-mail público.
3. Avaliar a lei brasileira do ECA Digital.
4. Criar a conta, pagar US$ 25 e verificar identidade e celular.
5. Enviar a chave de assinatura no Play Console.
6. Reunir 12 testadores por 14 dias seguidos.
7. Preencher os formulários e publicar.
8. Dizer se as imagens usaram IA. O Google pede essa declaração, e o desenho do
   destaque foi feito com ajuda do Claude.

## Regras do Google

Só documentação oficial, consultada em 26/12/2026. As páginas de
support.google.com foram lidas por um resumo automático: abra o link antes de
decidir algo por elas.

| Regra | O que diz | Fonte |
|---|---|---|
| SDK de destino | Android 16 (API 36) para apps novos e atualizações desde 31/08/2026 | [requisito](https://developer.android.com/google/play/requirements/target-sdk) |
| 16 KB | Vale para apps com código nativo. Atualizações sem suporte serão barradas a partir de 01/02/2027; trate como obrigatório já num app novo | [guia](https://developer.android.com/guide/practices/page-sizes), [ajuda](https://support.google.com/googleplay/android-developer/answer/17492799?hl=en) |
| AAB | Obrigatório para apps novos | [formato](https://developer.android.com/guide/app-bundle) |
| Conta pessoal | US$ 25, uma vez; 18 anos ou mais; documento | [conta](https://support.google.com/googleplay/android-developer/answer/6112435?hl=en), [identidade](https://support.google.com/googleplay/android-developer/answer/10841920?hl=en) |
| Verificação do celular | Aparelho físico, sem root, com Android 10 ou mais novo | [celular](https://support.google.com/googleplay/android-developer/answer/14316361?hl=en) |
| O que fica público | Nome do desenvolvedor, nome legal, país e e-mail. O endereço completo aparece se o app ganhar dinheiro | [dados públicos](https://support.google.com/googleplay/android-developer/answer/13628312?hl=en) |
| Teste fechado | 12 testadores inscritos por 14 dias seguidos; depois, análise de até cerca de 7 dias | [testes](https://support.google.com/googleplay/android-developer/answer/14151465?hl=en) |
| Privacidade | Política obrigatória para todos, na loja e no app, com um contato | [dados do usuário](https://support.google.com/googleplay/android-developer/answer/10144311?hl=en) |
| Segurança dos dados | Obrigatório mesmo sem coleta. Guardar só no aparelho não é coletar | [formulário](https://support.google.com/googleplay/android-developer/answer/10787469?hl=en) |
| Textos e imagens | Nome 30, curta 80, longa 4.000 caracteres; ícone 512; destaque 1024 × 500; 2 a 8 capturas | [textos](https://support.google.com/googleplay/android-developer/answer/9859152?hl=en), [imagens](https://support.google.com/googleplay/android-developer/answer/9866151?hl=en) |
| Imagens com IA | Precisam ser declaradas | [declaração](https://support.google.com/googleplay/android-developer/answer/17262077?hl=en) |
| Telas grandes | Capturas em abril de 2027; suporte em agosto de 2027 | [anúncio](https://developer.android.com/blog/posts/elevating-game-quality-foldables-large-screens-google-play), [requisitos](https://developer.android.com/games/large-screen/tier-3) |
| Brasil | ECA Digital: cabe a você decidir como se aplica. A API de faixa etária passa a responder no Brasil em janeiro de 2027 | [ajuda](https://support.google.com/googleplay/android-developer/answer/6223646?hl=en), [regiões](https://developer.android.com/distribute/age-appropriate-experiences/regional-protections) |

### APK do GitHub no Brasil

- **Hoje:** a verificação de desenvolvedor vale no Brasil desde 30/09/2026, mas
  só para instalações por sete lojas. Segundo o FAQ, um APK baixado direto ainda
  não é afetado.
- **Em 2027:** a exigência começa a se espalhar em janeiro, ao longo de vários
  meses, até valer para qualquer origem, inclusive o GitHub.
- **Para continuar instalável:** verificar a identidade e registrar o ID e o
  SHA-256 da chave. Quem distribui dentro e fora da loja usa só o Play Console.
- **Sem registro:** a instalação ainda será possível por adb ou por um processo
  avançado no celular, com espera de 24 horas na primeira vez.

Fontes: [guia](https://developer.android.com/developer-verification/guides),
[FAQ](https://developer.android.com/developer-verification/guides/faq),
[anúncio de 19/11/2026](https://developer.android.com/blog/posts/android-developer-verification-2027),
[Play Console](https://developer.android.com/developer-verification/guides/google-play-console),
[processo avançado](https://support.google.com/android/answer/17588095?hl=en).

### Não consegui confirmar

- A data exata em que um APK do GitHub passa a ser checado no Brasil. Uma página
  do Google contradiz o FAQ e sugere que já valeria.
- Se "sem anúncios" pode aparecer na descrição. No nome, não pode.
- Se um jogo só de celular escapa das regras de telas grandes.
- Se este app precisa consultar a faixa etária. É uma questão jurídica.
- A opção exata do formulário para app sem login, e se a declaração de app de
  governo é pedida a todos.
