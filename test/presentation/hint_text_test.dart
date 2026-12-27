import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/data/services/engine_technique_finder.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/hint_text.dart';
import 'package:sudoku_engine/sudoku_engine.dart' as engine;

final AppLocalizations pt = lookupAppLocalizations(const Locale('pt', 'BR'));
final AppLocalizations en = lookupAppLocalizations(const Locale('en'));

typedef Sample = ({HintStep step, Map<int, List<int>> candidates, int index});

/// Passos de verdade, tirados de partidas geradas, até ter [perTechnique] de
/// cada técnica.
Map<HintTechnique, List<Sample>> collect(int perTechnique) {
  final found = {for (final t in HintTechnique.values) t: <Sample>[]};
  final hard = engine.GenerationProfile(
    minClues: 22,
    maxClues: 28,
    minScore: 3,
    maxScore: 7,
  );
  for (var seed = 0; seed < 3000; seed++) {
    if (found.values.every((s) => s.length >= perTechnique)) break;
    final p = const engine.Generator().generate(hard, random: Random(seed));
    final cells = List<int>.of(p.givens);
    while (cells.contains(0)) {
      final hint = const EngineTechniqueFinder().explain(cells)!;
      final board = Board.fromGivens(cells);
      for (final (k, step) in hint.steps.indexed) {
        final list = found[step.technique]!;
        if (list.length >= perTechnique) continue;
        list.add((
          step: step,
          candidates: hint.candidatesAt(k, board),
          index: k,
        ));
      }
      cells[hint.cell] = p.solution[hint.cell];
    }
  }
  return found;
}

String why(AppLocalizations l, Sample s) =>
    hintWhyText(l, s.step, s.candidates, isFirst: s.index == 0);

void main() {
  final samples = collect(5);

  test('toda técnica tem texto nos dois idiomas, sem sobras de modelo', () {
    for (final MapEntry(:key, :value) in samples.entries) {
      expect(value, isNotEmpty, reason: key.name);
      for (final s in value) {
        for (final l in [pt, en]) {
          for (final text in [
            l.hintTechnique(key.name),
            hintLookText(l, s.step),
            why(l, s),
          ]) {
            expect(text.trim(), isNotEmpty, reason: key.name);
            expect(text, isNot(matches('[{}]|null|  | [.,;]')), reason: text);
          }
          expect(why(l, s), endsWith('.'));
          expect(why(l, s).length, lessThan(330), reason: why(l, s));
        }
        expect(why(pt, s), isNot(why(en, s)));
      }
    }
  });

  test('a primeira camada não entrega números nem casas', () {
    for (final list in samples.values) {
      for (final s in list) {
        expect(hintLookText(pt, s.step), isNot(contains('casa marcada')));
        expect(pt.hintTeaser(s.step.technique.name), isNot(matches(r'\d')));
        expect(en.hintTeaser(s.step.technique.name), isNot(matches(r'\d')));
      }
    }
  });

  test('o que o texto afirma vale no tabuleiro', () {
    bool sees(int a, int b) => a != b && Variant.classic.sharesUnit(a, b);
    samples.forEach((technique, list) {
      for (final s in list) {
        final p = s.step.pattern;
        final reason = '${technique.name}: ${why(pt, s)}';
        final gone = s.step.eliminated;
        // As casas cujo número, segundo o texto, é um só dos dois ou três.
        final ends = switch (technique) {
          HintTechnique.skyscraper ||
          HintTechnique.twoStringKite ||
          HintTechnique.wWing => [p[0], p[3]],
          HintTechnique.xyWing => [p[1], p[2]],
          HintTechnique.xyzWing => p,
          HintTechnique.xyChain => [p.first, p.last],
          _ => const <int>[],
        };
        for (final c in gone) {
          expect(ends.every((e) => sees(e, c.cell)), isTrue, reason: reason);
          expect(s.candidates[c.cell], contains(c.value), reason: reason);
        }
        if (ends.isNotEmpty) {
          expect({for (final c in gone) c.value}, hasLength(1));
          for (final e in ends) {
            expect(s.candidates[e], contains(gone.first.value), reason: reason);
          }
        }
        if (technique == HintTechnique.xyChain) {
          final z = gone.first.value;
          expect(
            why(pt, s),
            contains('${patternLetter(p.length - 1)}\u00a0=\u00a0$z.'),
            reason: 'a cadeia acaba no número que sai',
          );
          for (var k = 1; k < p.length; k++) {
            expect(sees(p[k - 1], p[k]), isTrue, reason: reason);
          }
        }
        if (technique == HintTechnique.wWing) {
          expect(sees(p[0], p[1]) && sees(p[2], p[3]), isTrue, reason: reason);
        }
      }
    });
  });

  test('exemplo de Pointing, palavra por palavra', () {
    const step = HintStep(
      technique: HintTechnique.pointing,
      units: [21],
      pattern: [27, 28],
      used: [(cell: 27, value: 7), (cell: 28, value: 7)],
      eliminated: [(cell: 33, value: 7), (cell: 35, value: 7)],
    );
    expect(
      hintLookText(pt, step),
      'Olhe o bloco 4 (meio, à esquerda). Um número que falta ali só cabe em '
      'casas de uma mesma linha ou coluna.',
    );
    expect(
      hintWhyText(pt, step, const {}, isFirst: true),
      'O 7 do bloco 4 só cabe nas casas marcadas, todas na linha 4. Uma delas '
      'será 7, então nenhuma outra casa da linha 4 pode ser 7.',
    );
    expect(
      hintBoardText(pt, step),
      'Riscados: 7 na linha 4, coluna 7; 7 na linha 4, coluna 9.',
    );
  });

  test('os números do par e do trio nus vêm com "ou"', () {
    final pair = samples[HintTechnique.nakedPair]!.first;
    expect(why(pt, pair), matches(r'só aceitam \d ou \d\.'));
    expect(why(en, pair), matches(r'can only be \d or \d\.'));
    final triple = samples[HintTechnique.nakedTriple]!.first;
    expect(why(pt, triple), matches(r'só aceitam \d, \d ou \d\.'));
    expect(why(en, triple), matches(r'can only be \d, \d or \d\.'));
  });

  test('a posição do bloco aparece só na primeira camada', () {
    const places = {
      1: ('em cima, à esquerda', 'top left'),
      2: ('em cima, no centro', 'top center'),
      3: ('em cima, à direita', 'top right'),
      4: ('meio, à esquerda', 'middle left'),
      5: ('centro', 'center'),
      6: ('meio, à direita', 'middle right'),
      7: ('embaixo, à esquerda', 'bottom left'),
      8: ('embaixo, no centro', 'bottom center'),
      9: ('embaixo, à direita', 'bottom right'),
    };
    for (final MapEntry(key: n, value: (inPt, inEn)) in places.entries) {
      final step = HintStep(
        technique: HintTechnique.hiddenSingleBox,
        units: [17 + n],
        pattern: const [0],
        used: const [(cell: 0, value: 7)],
        eliminated: const [],
      );
      expect(hintLookText(pt, step), startsWith('Olhe o bloco $n ($inPt). '));
      expect(hintLookText(en, step), startsWith('Look at box $n ($inEn). '));
      expect(
        hintWhyText(pt, step, const {}, isFirst: true),
        startsWith('O 7 do bloco $n só cabe'),
      );
    }
  });

  test('a retângulo único avisa que depende de solução única; a contradição, '
      'que é teste de hipótese', () {
    for (final s in samples[HintTechnique.uniqueRectangle]!) {
      expect(why(pt, s), contains('depende de a solução ser única'));
      expect(why(en, s), contains('depends on the puzzle having a single'));
    }
    for (final s in samples[HintTechnique.contradiction]!) {
      expect(why(pt, s), contains('teste de hipótese'));
      expect(why(pt, s), isNot(contains('técnica comum')));
      // Que não é uma técnica comum, a primeira camada já diz.
      expect(hintLookText(pt, s.step), contains('não uma técnica comum'));
      expect(hintLookText(en, s.step), contains('not a common technique'));
    }
  });
}
