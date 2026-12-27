# Teste do desafio diário e do leitor de QR no A34

Leva uns 15 minutos. O "Sudoku Teste" instala **ao lado** do seu Sudoku e não
toca na sua partida nem nas suas estatísticas. Não desinstale o seu.

1. **Instale** `sudoku-teste.apk`. Se já houver um "Sudoku Teste" antigo e o
   Android recusar, desinstale só ele: a chave de debug muda a cada build.
2. **Meça.** Feche os outros apps, abra o Sudoku Teste e toque em **Teste no
   celular > Medir a geração**. Deixe a tela acesa até o fim. Esperado: "OK" nos
   quatro níveis (p95 abaixo de 500 ms).
3. **Toque em "Conferir os tabuleiros fixos".** Esperado: "OK, 16 de 16 iguais".
4. **Leia os QR em modo avião.** No PC, abra `qr-convite.png`. Toque em **Abrir
   o leitor de QR**, permita a câmera e aponte. Faça o mesmo com
   `qr-revanche.png`. Esperado: "lido certo" nos dois.
5. **Olhe a tela da câmera.** O texto e a imagem não podem ficar embaixo da
   barra de status nem dos botões do Android. Abra de novo e volte sem ler: o app
   continua.
6. **Toque em "Copiar resultados"** e me mande o texto. Se algo da câmera ficou
   torto, mande também uma captura.
7. **Jogue um diário.** Início > Desafio diário > hoje > Fácil. Faça uma jogada,
   volte na hora e abra de novo: a jogada continua lá. Feche o app pelos
   recentes e confira outra vez. Termine: o nível fica "Concluído".
8. **Veja que nada se mistura.** Comece uma partida normal, jogue num diário de
   outro dia e volte: "Continuar" abre a partida normal como estava.
9. **TalkBack no calendário.** Ligue o TalkBack e abra o Desafio diário. Passe
   por hoje, por um dia concluído e por um dia futuro. Esperado: "hoje, 27 de
   dezembro, 1 de 4 concluídos", e o futuro como desativado. Troque de mês,
   escolha um dia e abra um nível só pelo TalkBack.
10. **32 bits (opcional).** Instale `sudoku-teste-32.apk`, que fica ao lado do
    outro, e repita o passo 3. O resultado tem que dizer `android_arm`. Se o
    Android recusar por incompatibilidade, o celular não roda apps de 32 bits: me
    avise, e o item continua em aberto.
