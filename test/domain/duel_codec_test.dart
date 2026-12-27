import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/services/engine_puzzle_checker.dart';
import 'package:sudoku/data/services/engine_puzzle_generator.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel_code.dart';
import 'package:sudoku/domain/services/duel_codec.dart';

import '../support/fakes.dart';

const _id = '3a9107c45e22b86d';
const _otherId = '5d20f1b7096ce384';

// Os três códigos abaixo foram montados à parte, por um programa em Python
// que segue a tabela do plano. São os mesmos das imagens de QR do teste.
const _inviteText =
    'SUDOKU:CEBDVEIHYRPCFODNAAVS7H5YEIDOBOBQBT7QPTGA4RVDF6OGUW464UO7S62ME7GZ'
    'TPO3RNVVJEDOS';
const _rematchText =
    'SUDOKU:CMAV2IHRW4EWZY4EAAD5EYE2XCX44HRW4E56NWAVALQDNNWKSZQYTBP6KRTOK446'
    'PHRRRAB2SED4IXRCXBWQAAXSAIA5JGHTUA';
const _reportText = 'SUDOKU:CI5JCB6ELYRLQ3IAALZAEACMDCIB6';

final _invite = DuelInvite(
  _id,
  level: Difficulty.hard,
  givens: parseGrid(
    '005000600740610000000705802000040000981000000'
    '000037080050000063100300020020000950',
  ),
);

DuelReport _report({
  String id = _id,
  bool fromHost = false,
  int seconds = 754,
  int mistakes = 2,
  bool gaveUp = false,
  bool approximate = false,
}) => DuelReport(
  id,
  fromHost: fromHost,
  result: DuelResult(
    time: Duration(seconds: seconds),
    mistakes: mistakes,
    gaveUp: gaveUp,
    approximate: approximate,
  ),
);

final _rematch = DuelRematch(
  _otherId,
  level: Difficulty.medium,
  givens: parseGrid(
    '000905701008030000070000903045089300060000108'
    '080600470007061039000300040350800000',
  ),
  previous: _report(fromHost: true),
);

Matcher _fails(DuelCodeError error) =>
    throwsA(isA<DuelCodeException>().having((e) => e.error, 'error', error));

/// Um código com os bytes [body] e o CRC certo.
String _signed(List<int> body) {
  var crc = 0xFFFFFFFF;
  for (final b in body) {
    crc ^= b;
    for (var i = 0; i < 8; i++) {
      crc = crc & 1 == 1 ? crc >> 1 ^ 0xEDB88320 : crc >> 1;
    }
  }
  crc ^= 0xFFFFFFFF;
  final bits = [
    ...body,
    for (final s in [24, 16, 8, 0]) crc >> s & 0xFF,
  ].map((b) => b.toRadixString(2).padLeft(8, '0')).join();
  final padded = bits.padRight((bits.length + 4) ~/ 5 * 5, '0');
  return DuelCodec.prefix +
      [
        for (var i = 0; i < padded.length; i += 5)
          'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'[int.parse(
            padded.substring(i, i + 5),
            radix: 2,
          )],
      ].join();
}

List<int> _body(String code) {
  final bits = [
    for (final ch in code.substring(DuelCodec.prefix.length).split(''))
      'ABCDEFGHIJKLMNOPQRSTUVWXYZ234567'
          .indexOf(ch)
          .toRadixString(2)
          .padLeft(5, '0'),
  ].join();
  final bytes = [
    for (var i = 0; i + 8 <= bits.length; i += 8)
      int.parse(bits.substring(i, i + 8), radix: 2),
  ];
  return bytes.sublist(0, bytes.length - 4);
}

String _inviteOf(List<int> givens) =>
    DuelCodec.encode(DuelInvite(_id, level: Difficulty.easy, givens: givens));

void main() {
  group('formato', () {
    test('é o do plano, conferido por um programa à parte', () {
      expect(DuelCodec.encode(_invite), _inviteText);
      expect(DuelCodec.encode(_rematch), _rematchText);
      expect(DuelCodec.encode(_report()), _reportText);
      expect(DuelCodec.decode(_inviteText), _invite);
      expect(DuelCodec.decode(_rematchText), _rematch);
      expect(DuelCodec.decode(_reportText), _report());
    });

    test('tamanhos previstos', () {
      expect(_inviteText, hasLength(84));
      expect(_reportText, hasLength(36));
      expect(_rematchText, hasLength(105));
    });
  });

  group('ida e volta', () {
    test('resultado, com todas as marcas e nos limites', () {
      for (final fromHost in [true, false]) {
        for (final gaveUp in [true, false]) {
          for (final approximate in [true, false]) {
            for (final seconds in [0, 1, 255, 256, 65536, 86400]) {
              for (final mistakes in [0, 255]) {
                final report = _report(
                  fromHost: fromHost,
                  gaveUp: gaveUp,
                  approximate: approximate,
                  seconds: seconds,
                  mistakes: mistakes,
                );
                expect(DuelCodec.decode(DuelCodec.encode(report)), report);
              }
            }
          }
        }
      }
    });

    test('revanche já começada', () {
      final started = DuelRematch(
        _rematch.id,
        level: _rematch.level,
        givens: _rematch.givens,
        previous: _rematch.previous,
        started: true,
      );
      expect(DuelCodec.decode(DuelCodec.encode(started)), started);
      expect(started, isNot(_rematch));
    });

    test('mais de 255 erros viram 255', () {
      final read = DuelCodec.decode(DuelCodec.encode(_report(mistakes: 300)));
      expect((read as DuelReport).result.mistakes, 255);
    });

    for (final level in Difficulty.values) {
      test('1.000 tabuleiros: ${level.name}', () {
        final random = Random(level.index);
        // Poucos tabuleiros gerados e muitas variações deles: trocar os
        // números entre si e girar mantém a solução única.
        final bases = [
          for (var seed = 0; seed < 5; seed++)
            EnginePuzzleGenerator.generateWithin(
              const Duration(seconds: 30),
              EnginePuzzleGenerator.profileFor(level),
              seed,
            ).givens,
        ];
        for (var n = 0; n < 1000; n++) {
          final digits = [1, 2, 3, 4, 5, 6, 7, 8, 9]..shuffle(random);
          var givens = [
            for (final v in bases[n % bases.length])
              if (v == 0) 0 else digits[v - 1],
          ];
          for (var turn = random.nextInt(4); turn > 0; turn--) {
            givens = [
              for (var r = 0; r < 9; r++)
                for (var c = 0; c < 9; c++) givens[(8 - c) * 9 + r],
            ];
          }
          final id = [
            for (var i = 0; i < 16; i++) random.nextInt(16).toRadixString(16),
          ].join();
          final invite = DuelInvite(id, level: level, givens: givens);
          final rematch = DuelRematch(
            id,
            level: level,
            givens: givens,
            previous: _report(seconds: n, mistakes: n % 256),
          );
          expect(DuelCodec.decode(DuelCodec.encode(invite)), invite);
          expect(DuelCodec.decode(DuelCodec.encode(rematch)), rematch);
        }
      });
    }
  });

  group('texto colado', () {
    test('acha o código dentro da mensagem', () {
      expect(
        DuelCodec.decode('Oi! Duelo de Sudoku.\n$_inviteText\nBora?'),
        _invite,
      );
      expect(DuelCodec.decode('*$_reportText*'), _report());
      expect(DuelCodec.decode(_reportText.toLowerCase()), _report());
    });

    test('com vários códigos, usa o primeiro que servir', () {
      final broken = _inviteText.replaceFirst('CEBD', 'CEBE');
      expect(DuelCodec.decode('$broken\n$_reportText'), _report());
    });

    test('vazio, sem código ou só o prefixo', () {
      for (final text in [
        '',
        '   ',
        'oi',
        'SUDOKU:',
        'SUDOKU:!!',
        'SUDOKU:A',
      ]) {
        expect(
          () => DuelCodec.decode(text),
          _fails(DuelCodeError.notFound),
          reason: text,
        );
      }
    });

    test('grande demais é recusado antes de ser lido', () {
      // Um código bom no começo: se o texto fosse lido, seria aceito.
      final long = _inviteText + ' ' * DuelCodec.maxTextLength;
      expect(() => DuelCodec.decode(long), _fails(DuelCodeError.notFound));
      final huge = _inviteText + ' ' * (10 * 1024 * 1024);
      final watch = Stopwatch()..start();
      expect(() => DuelCodec.decode(huge), _fails(DuelCodeError.notFound));
      expect(watch.elapsed, lessThan(const Duration(milliseconds: 20)));
      final longCode = 'SUDOKU:${'A' * 194}';
      expect(longCode.length, greaterThan(DuelCodec.maxCodeLength));
      expect(() => DuelCodec.decode(longCode), _fails(DuelCodeError.notFound));
    });

    test('no limite exato ainda serve', () {
      final text = _inviteText.padRight(DuelCodec.maxTextLength);
      expect(DuelCodec.decode(text), _invite);
    });

    test('cortado em qualquer ponto', () {
      for (final code in [_inviteText, _reportText, _rematchText]) {
        for (var end = 0; end < code.length; end++) {
          expect(
            () => DuelCodec.decode(code.substring(0, end)),
            _fails(DuelCodeError.notFound),
            reason: '$end de ${code.length}',
          );
        }
      }
    });

    test('com qualquer letra trocada', () {
      for (final code in [_inviteText, _reportText, _rematchText]) {
        for (var i = 7; i < code.length; i++) {
          final other = code[i] == 'A' ? 'B' : 'A';
          expect(
            () => DuelCodec.decode(code.replaceRange(i, i + 1, other)),
            _fails(DuelCodeError.notFound),
            reason: 'letra $i',
          );
        }
      }
    });

    test('20.000 códigos ao acaso nunca lançam outra coisa', () {
      final random = Random(1);
      for (var n = 0; n < 20000; n++) {
        // Metade com o CRC certo, para passar da primeira barreira.
        final bytes = [
          16 + random.nextInt(5),
          for (var i = random.nextInt(70); i > 0; i--) random.nextInt(256),
        ];
        final text = n.isEven
            ? _signed(bytes)
            : 'SUDOKU:${_signed(bytes).substring(9)}';
        try {
          DuelCodec.decode(text);
        } on DuelCodeException {
          // É a única saída aceitável, além de um código bom.
        }
      }
    });
  });

  group('código inteiro, mas que não serve', () {
    test('versão mais nova, de qualquer tamanho', () {
      for (final body in [
        [0x21, ..._body(_inviteText).skip(1)],
        [0x21, 9, 9],
        [0xF2],
        // Tipo que esta versão não conhece.
        [0x14, 1, 2, 3],
      ]) {
        expect(
          () => DuelCodec.decode(_signed(body)),
          _fails(DuelCodeError.newer),
        );
      }
    });

    test('campos fora da faixa ou sobrando', () {
      final invite = _body(_inviteText);
      final report = _body(_reportText);
      for (final body in [
        [0x01, ...invite.skip(1)], // versão 0
        [0x10, ...invite.skip(1)], // tipo 0
        List.of(invite)..[1] = 4, // nível
        [...invite, 0], // byte a mais
        invite.sublist(0, 20),
        List.of(report)..[9] = 2, // mais de 24 horas
        List.of(report)..[13] = 8, // marca desconhecida
      ]) {
        expect(
          () => DuelCodec.decode(_signed(body)),
          _fails(DuelCodeError.notFound),
        );
      }
    });

    test('tabuleiro impossível', () {
      final full = List.of(puzzleSolution);
      final repeated = List.of(puzzleGivens)..[2] = 5;
      final sixteen = List.filled(81, 0);
      for (var i = 0, n = 0; n < 16; i++) {
        if (puzzleGivens[i] != 0) {
          sixteen[i] = puzzleGivens[i];
          n++;
        }
      }
      for (final givens in [List.filled(81, 0), sixteen, repeated, full]) {
        expect(
          () => DuelCodec.decode(_inviteOf(givens)),
          _fails(DuelCodeError.badPuzzle),
        );
      }
      // Um número maior que 81 noves.
      final body = _body(_inviteText)..fillRange(10, 44, 0xFF);
      expect(
        () => DuelCodec.decode(_signed(body)),
        _fails(DuelCodeError.badPuzzle),
      );
    });
  });

  group('EnginePuzzleChecker', () {
    const checker = EnginePuzzleChecker();

    test('devolve a solução única', () async {
      expect(await checker.solve(puzzleGivens), puzzleSolution);
    });

    test('recusa sem solução e com mais de uma', () async {
      final two = List.of(puzzleGivens)..fillRange(0, 40, 0);
      // Sem repetição aparente, mas incompatível com o resto.
      final none = List.of(puzzleGivens)..[2] = 1;
      expect(DuelCodec.looksPlayable(none), isTrue);
      expect(await checker.solve(two), isNull);
      expect(await checker.solve(none), isNull);
    });

    test('difícil demais de conferir: recusa dentro do limite', () async {
      final hard = parseGrid('''
        .....5.8.
        ...6.1.43
        .........
        .1.5.....
        ...1.6...
        3.......5
        53.....61
        ........4
        .........
      ''');
      expect(DuelCodec.looksPlayable(hard), isTrue);
      final watch = Stopwatch()..start();
      expect(await checker.solve(hard), isNull);
      expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
    });
  });
}
