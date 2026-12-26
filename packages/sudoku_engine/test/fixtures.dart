/// Tabuleiros conhecidos usados nos testes.
library;

import 'package:sudoku_engine/src/grid.dart';

List<int> parse(String s) {
  final digits = s.replaceAll(RegExp(r'\s'), '').replaceAll('.', '0');
  return [for (final ch in digits.split('')) int.parse(ch)];
}

/// Puzzle clássico com solução única.
final List<int> classicPuzzle = parse('''
53..7....
6..195...
.98....6.
8...6...3
4..8.3..1
7...2...6
.6....28.
...419..5
....8..79
''');

/// Solução de [classicPuzzle].
final List<int> classicSolution = parse('''
534678912
672195348
198342567
859761423
426853791
713924856
961537284
287419635
345286179
''');

/// Puzzle difícil com 17 pistas (mínimo possível), solução única.
final List<int> seventeenClues = parse('''
.......1.
4........
.2.......
....5.4.7
..8...3..
..1.9....
3..4..2..
.5.1.....
...8.6...
''');

/// Puzzle de 27 pistas que não se resolve só com singles.
final List<int> needsMoreThanSingles = parse('''
..67..85.
.....56..
.5...834.
9..18...5
5..3.91..
23..4....
..9....7.
........1
.7.83....
''');

/// Candidatos iniciais de um tabuleiro, só pelos números visíveis.
List<int> candidatesOf(List<int> cells) => [
  for (var i = 0; i < cellCount; i++)
    if (cells[i] != 0)
      0
    else
      [
        for (var j = 0; j < cellCount; j++)
          if (cells[j] != 0 &&
              (rowOf[i] == rowOf[j] ||
                  colOf[i] == colOf[j] ||
                  boxOf[i] == boxOf[j]))
            bitOf(cells[j]),
      ].fold(allCandidates, (m, bit) => m & ~bit),
];
