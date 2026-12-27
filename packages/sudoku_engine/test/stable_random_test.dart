import 'dart:io';
import 'dart:math';

import 'package:sudoku_engine/src/stable_random.dart';
import 'package:test/test.dart';

void main() {
  // Valores calculados por outra implementação do sfc32, em Python.
  test('a sequência de cada semente é fixa', () {
    const expected = {
      0: [300799810, 1695705705, 1560491283, 2386299552],
      1: [2677044200, 355546957, 1053930227, 1322709710],
      83172: [1024408718, 1672554164, 1232423114, 478076812],
      4294967301: [2005426103, 1887701915, 1563167963, 2927811023],
    };
    for (final MapEntry(key: seed, value: outputs) in expected.entries) {
      final random = StableRandom(seed);
      expect(
        [for (var i = 0; i < 4; i++) random.nextInt(1 << 32)],
        outputs,
        reason: 'semente $seed',
      );
    }
  });

  test('o embaralhamento é fixo', () {
    final list = List<int>.generate(9, (i) => i);
    stableShuffle(list, StableRandom(7));
    expect(list, [3, 8, 6, 5, 2, 1, 0, 7, 4]);
  });

  test('nextInt fica na faixa e usa todos os valores', () {
    final random = StableRandom(3);
    final counts = List<int>.filled(9, 0);
    for (var i = 0; i < 9000; i++) {
      counts[random.nextInt(9)]++;
    }
    for (final n in counts) {
      expect(n, inInclusiveRange(850, 1150));
    }
    expect(random.nextInt(1), 0);
    expect(() => random.nextInt(0), throwsRangeError);
    expect(() => random.nextInt((1 << 32) + 1), throwsRangeError);
  });

  test('nextDouble fica em [0, 1) e nextBool se divide', () {
    final random = StableRandom(4);
    var sum = 0.0;
    var heads = 0;
    for (var i = 0; i < 5000; i++) {
      final x = random.nextDouble();
      expect(x, allOf(greaterThanOrEqualTo(0), lessThan(1)));
      sum += x;
      if (random.nextBool()) heads++;
    }
    expect(sum / 5000, closeTo(0.5, 0.03));
    expect(heads, inInclusiveRange(2300, 2700));
  });

  // A sequência do `Random` e o algoritmo de `List.shuffle` são do SDK e podem
  // mudar. O motor só cria um `Random` quando ninguém passa outro.
  test('o motor não usa o sorteio nem o embaralhamento do SDK', () {
    final uses = <String>[];
    for (final file in Directory('lib').listSync(recursive: true)) {
      if (file is! File) continue;
      for (final line in file.readAsLinesSync()) {
        if (line.trimLeft().startsWith('//')) continue;
        if (line.contains(RegExp(r'\.shuffle\(|(?<!\w)Random(\.secure)?\('))) {
          uses.add(line.trim());
        }
      }
    }
    expect(uses.toSet(), {'final rng = random ?? Random();'});
  });

  test('sementes vizinhas dão sequências sem relação', () {
    final first = {
      for (var s = 0; s < 1000; s++) StableRandom(s).nextInt(1 << 32),
    };
    expect(first, hasLength(1000));
    expect(first.reduce(max), greaterThan(0xF0000000));
    expect(first.reduce(min), lessThan(0x0FFFFFFF));
  });
}
