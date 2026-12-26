# Plano: APK oficial de teste

Situação: só planejado. O workflow ainda não existe.

**Para quê:** instalar a versão nova por cima do Sudoku do Galaxy A34, com a
chave oficial, antes da tag da v1.1.0.

## Como vai funcionar

Um workflow novo, `apk-oficial.yml`, que só roda quando o dono clica em "Run
workflow". Sem tag, sem release e sem permissão de escrita no repositório.

1. Roda o mesmo CI de sempre. Se algo falhar, nada é assinado.
2. Gera só o APK `arm64-v8a`, a partir de `lib/main.dart`, com a chave dos
   secrets. A chave é apagada do runner no fim, mesmo se der erro.
3. Confere, antes de guardar:
   - o SHA-256 do certificado é o da v1.0.1:
     `1a07f1d67a383e2a9fb96378249ca39524ea8b93cdcfa5932b23dc392f364fa4`;
   - o `versionCode` é maior que 2003, o da v1.0.1;
   - `tool/release/check_official.py` aceita o pacote.
4. Guarda o APK como artefato por 1 dia.

## Versão

Nome `1.1.0-teste` e `versionCode` 2004. A próxima release também será 2004 ou
mais (2000 + número da execução do `release.yml`, que está em 3). O Android
aceita instalar por cima com o mesmo número, então a v1.1.0 final entra sobre o
teste.

## Cuidados

- O botão só aparece se o arquivo estiver na `main`, então o workflow depende de
  um push autorizado da `main`.
- O repositório é público: quem tem conta no GitHub pode baixar o artefato
  enquanto ele existir. Baixe e apague logo.
- A instalação não tem volta. A partida passa para o formato novo, e voltar à
  v1.0.1 exige desinstalar, o que apaga a partida.
