/// Geometria do tabuleiro 9×9 e tabelas pré-calculadas.
///
/// Um tabuleiro é representado como uma lista de 81 inteiros, linha a linha.
/// O valor 0 indica célula vazia; 1 a 9 são os números.
library;

import 'dart:typed_data';

/// Número de células do tabuleiro.
const int cellCount = 81;

/// Tamanho do lado do tabuleiro.
const int size = 9;

/// Máscara com os nove bits de candidatos ligados.
const int allCandidates = 0x1FF;

/// Linha (0 a 8) de cada célula.
final Uint8List rowOf = Uint8List.fromList(
  List<int>.generate(cellCount, (i) => i ~/ size),
);

/// Coluna (0 a 8) de cada célula.
final Uint8List colOf = Uint8List.fromList(
  List<int>.generate(cellCount, (i) => i % size),
);

/// Bloco 3×3 (0 a 8) de cada célula, da esquerda para a direita e de cima
/// para baixo.
final Uint8List boxOf = Uint8List.fromList(
  List<int>.generate(cellCount, (i) => (i ~/ 27) * 3 + (i % size) ~/ 3),
);

/// As 27 unidades do tabuleiro (9 linhas, 9 colunas e 9 blocos), cada uma
/// com os índices das suas 9 células.
final List<List<int>> units = List<List<int>>.unmodifiable([
  for (var r = 0; r < size; r++)
    List<int>.unmodifiable([for (var c = 0; c < size; c++) r * size + c]),
  for (var c = 0; c < size; c++)
    List<int>.unmodifiable([for (var r = 0; r < size; r++) r * size + c]),
  for (var b = 0; b < size; b++)
    List<int>.unmodifiable([
      for (var i = 0; i < cellCount; i++)
        if (boxOf[i] == b) i,
    ]),
]);

/// Quantidade de bits ligados para cada máscara de 9 bits.
final Uint8List bitCount = Uint8List.fromList(
  List<int>.generate(allCandidates + 1, (m) {
    var n = 0;
    var v = m;
    while (v != 0) {
      v &= v - 1;
      n++;
    }
    return n;
  }),
);

/// Máscara de um único número (1 a 9).
int bitOf(int value) => 1 << (value - 1);

/// Número (1 a 9) do bit menos significativo ligado em [mask].
int lowestValue(int mask) {
  var v = 1;
  var m = mask;
  while (m & 1 == 0) {
    m >>= 1;
    v++;
  }
  return v;
}

/// Lança [ArgumentError] se [cells] não for um tabuleiro com 81 valores
/// entre 0 e 9.
void checkShape(List<int> cells) {
  if (cells.length != cellCount) {
    throw ArgumentError.value(
      cells.length,
      'cells.length',
      'o tabuleiro precisa ter 81 células',
    );
  }
  for (final v in cells) {
    if (v < 0 || v > size) {
      throw ArgumentError.value(v, 'cells', 'valores devem estar entre 0 e 9');
    }
  }
}
