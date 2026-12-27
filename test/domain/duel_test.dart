import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/entities/duel_code.dart';
import 'package:sudoku/domain/services/duel_codec.dart';
import 'package:sudoku/domain/usecases/duel_actions.dart';
import 'package:sudoku/domain/usecases/place_number.dart';

import '../support/duel_phone.dart';
import '../support/fakes.dart';

const _minute = Duration(minutes: 1);

void main() {
  late DuelPhone ana;
  late DuelPhone bruno;

  setUp(() {
    DuelPhone phone(String name) {
      final directory = Directory.systemTemp.createTempSync('duel_$name');
      addTearDown(() => directory.deleteSync(recursive: true));
      return DuelPhone(directory, name: name);
    }

    ana = phone('a');
    bruno = phone('b');
  });

  /// Ana convida e Bruno aceita.
  Future<String> invited() async {
    final id = await ana.create();
    expect(await bruno.accept(await ana.invite(id)), id);
    return id;
  }

  Future<Duration> elapsed(DuelPhone phone, String id) async =>
      (await phone.actions.elapsed(id))!;

  group('tempo', () {
    test('o app fechado não para nem muda a conta', () async {
      final id = await ana.create();
      await ana.actions.start(id);
      ana.clock.advance(Duel.countdown + _minute);
      ana.restart();
      expect(await elapsed(ana, id), _minute);
      ana.clock.advance(_minute);
      ana.restart();
      expect(await elapsed(ana, id), _minute * 2);
    });

    test('mudar a hora do celular não muda o tempo', () async {
      final id = await ana.create();
      await ana.actions.start(id);
      ana.clock.advance(Duel.countdown + _minute);
      for (final change in const [Duration(hours: 1), Duration(hours: -3)]) {
        ana.clock.wall = ana.clock.wall.add(change);
        ana.restart();
        expect(await elapsed(ana, id), _minute);
      }
      await ana.actions.finish(id, mistakes: 0);
      expect((await ana.duel(id)).mine!.approximate, isFalse);
    });

    test('reiniciar continua do último tempo guardado e marca', () async {
      final id = await ana.create();
      await ana.actions.start(id);
      ana.clock.advance(Duel.countdown + _minute * 5);
      await TimedDuelGame(ana.actions.duels, ana.clock, id).save(newSession());
      ana.clock
        ..advance(_minute)
        ..reboot(off: _minute * 2);
      ana.restart();
      // 5 minutos guardados, 1 sem gravar e 2 desligado.
      expect(await elapsed(ana, id), _minute * 8);
      // A partir daí, conta de novo pelo relógio do aparelho.
      await ana.book;
      ana.clock
        ..advance(_minute)
        ..wall = DateTime.utc(2030);
      expect(await elapsed(ana, id), _minute * 9);
      await ana.actions.finish(id, mistakes: 0);
      final mine = (await ana.duel(id)).mine!;
      expect(mine.time, _minute * 9);
      expect(mine.approximate, isTrue);
      expect(DuelCodec.encode((await ana.duel(id)).report!), isNotEmpty);
    });

    test('reiniciar com a hora atrasada não devolve tempo', () async {
      final id = await ana.create();
      await ana.actions.start(id);
      ana.clock.advance(Duel.countdown + _minute * 5);
      await TimedDuelGame(ana.actions.duels, ana.clock, id).save(newSession());
      ana.clock
        ..reboot()
        ..wall = DateTime.utc(2020);
      expect(await elapsed(ana, id), _minute * 5);
    });

    test('reinício durante a contagem', () async {
      final id = await ana.create();
      await ana.actions.start(id);
      ana.clock.advance(const Duration(seconds: 1));
      expect(await elapsed(ana, id), const Duration(seconds: -2));
      ana.clock.reboot(off: const Duration(seconds: 30));
      expect(await elapsed(ana, id), const Duration(seconds: 28));
    });

    test('sem o número de inicializações, o relógio menor denuncia', () async {
      ana.clock.bootCount = 0;
      final id = await ana.create();
      await ana.actions.start(id);
      ana.clock
        ..advance(Duel.countdown + _minute)
        ..reboot(off: _minute)
        ..bootCount = 0;
      expect(await elapsed(ana, id), _minute * 2);
    });
  });

  group('tentativa única', () {
    test('fechar o app na contagem usa a tentativa', () async {
      final id = await invited();
      final message = await ana.invite(id);
      expect(await bruno.actions.start(id), StartOutcome.started);
      bruno.clock.advance(const Duration(seconds: 1));
      bruno.restart();
      expect((await bruno.duel(id)).state, DuelState.playing);
      expect(await bruno.accept(message), id);
      expect(await bruno.actions.start(id), StartOutcome.alreadyStarted);
      expect(await elapsed(bruno, id), const Duration(seconds: -2));
    });

    test('o convite já jogado mostra o resultado', () async {
      final id = await invited();
      final message = await ana.invite(id);
      await bruno.play(id, 60);
      bruno.restart();
      expect(await bruno.accept(message), id);
      expect((await bruno.duel(id)).state, DuelState.done);
      expect(await bruno.actions.start(id), StartOutcome.alreadyStarted);
      expect((await bruno.duel(id)).mine!.time, _minute);
    });

    test('nem sair da lista nem sair dos 50 abre outra', () async {
      final id = await invited();
      final message = await ana.invite(id);
      await bruno.play(id, 60);
      await bruno.actions.hide(id);
      expect(await bruno.accept(message), id);
      expect((await bruno.duel(id)).hidden, isFalse);
      expect(await bruno.actions.start(id), StartOutcome.alreadyStarted);
      for (var i = 0; i < DuelBook.recentLimit; i++) {
        await bruno.create();
      }
      final book = await bruno.book;
      expect(book.duels, hasLength(DuelBook.recentLimit));
      expect(book[id], isNull);
      expect(await bruno.refuse(message), CodeRefusal.alreadyPlayed);
    });

    test('se o começo não puder ser gravado, a tentativa continua', () async {
      final id = await ana.create();
      ana.clock.fail = true;
      expect(await ana.actions.start(id), StartOutcome.failed);
      ana.clock.fail = false;
      expect((await ana.duel(id)).state, DuelState.ready);
      expect(await ana.actions.start(id), StartOutcome.started);
    });

    test('um duelo por vez', () async {
      final first = await ana.create();
      final second = await ana.create();
      await ana.actions.start(first);
      expect(await ana.actions.start(second), StartOutcome.busy);
      expect((await ana.duel(second)).state, DuelState.ready);
      await ana.actions.giveUp(first, mistakes: 0);
      expect(await ana.actions.start(second), StartOutcome.started);
    });

    test('o duelo em andamento nunca sai dos 50', () async {
      final id = await ana.create();
      await ana.actions.start(id);
      for (var i = 0; i < DuelBook.recentLimit + 5; i++) {
        await ana.create();
      }
      expect((await ana.book).playing!.id, id);
    });
  });

  group('24 horas', () {
    test('com o app fechado, vira desistência contada uma vez', () async {
      final id = await ana.create();
      await ana.actions.start(id);
      final board = (await ana.actions.resume(id)).valueOrNull!.session;
      await TimedDuelGame(
        ana.actions.duels,
        ana.clock,
        id,
      ).save(const PlaceNumber()(board, 2, 1));
      ana.clock.advance(
        Duel.countdown + const Duration(hours: 23, minutes: 59),
      );
      ana.restart();
      expect((await ana.duel(id)).state, DuelState.playing);
      ana.clock.advance(_minute);
      for (var i = 0; i < 3; i++) {
        ana.restart();
        final duel = await ana.duel(id);
        expect(duel.mine!.gaveUp, isTrue);
        expect(duel.mine!.time, Duel.limit);
        expect(duel.mine!.mistakes, 1);
        expect(duel.unseen, isTrue);
        expect((await ana.stats).duels.lost, 1);
      }
      expect(ana.gameFile.existsSync(), isFalse);
      await ana.actions.seen(id);
      expect((await ana.duel(id)).unseen, isFalse);
    });

    test('também depois de reiniciar', () async {
      final id = await ana.create();
      await ana.actions.start(id);
      ana.clock.reboot(off: const Duration(hours: 25));
      expect((await ana.duel(id)).mine!.gaveUp, isTrue);
    });

    test('completar o tabuleiro depois do prazo não vale', () async {
      final id = await ana.create();
      await ana.play(id, const Duration(hours: 24).inSeconds);
      expect((await ana.duel(id)).mine!.gaveUp, isTrue);
    });
  });

  group('resultado', () {
    /// Joga dos dois lados e troca os resultados.
    Future<(Duel, Duel)> played({
      required int a,
      required int b,
      bool aGivesUp = false,
      bool bGivesUp = false,
    }) async {
      final id = await invited();
      await ana.play(id, a, gaveUp: aGivesUp);
      await bruno.play(id, b, gaveUp: bGivesUp);
      expect(await ana.accept(await bruno.report(id)), id);
      expect(await bruno.accept(await ana.report(id)), id);
      return (await ana.duel(id), await bruno.duel(id));
    }

    Future<void> counted(DuelPhone phone, int won, int lost) async {
      final duels = (await phone.stats).duels;
      expect((duels.won, duels.lost), (won, lost), reason: phone.name);
    }

    test('vitória e derrota', () async {
      final (a, b) = await played(a: 100, b: 101);
      expect(a.outcome, DuelOutcome.won);
      expect(b.outcome, DuelOutcome.lost);
      expect(a.scoreAfter, (mine: 1, theirs: 0));
      expect(b.scoreAfter, (mine: 0, theirs: 1));
      await counted(ana, 1, 0);
      await counted(bruno, 0, 1);
    });

    test('empate em segundos iguais não conta', () async {
      final (a, b) = await played(a: 100, b: 100);
      expect(a.outcome, DuelOutcome.draw);
      expect(b.outcome, DuelOutcome.draw);
      expect(a.scoreAfter, (mine: 0, theirs: 0));
      await counted(ana, 0, 0);
      await counted(bruno, 0, 0);
      expect((await ana.stats).duels.best[Difficulty.hard]!.inSeconds, 100);
    });

    test('quem desiste perde, mesmo com menos tempo', () async {
      final (a, b) = await played(a: 5, b: 900, aGivesUp: true);
      expect(a.outcome, DuelOutcome.lost);
      expect(b.outcome, DuelOutcome.won);
      await counted(ana, 0, 1);
      await counted(bruno, 1, 0);
      expect((await ana.stats).duels.best, isEmpty);
    });

    test('os dois desistem: cada um tem a própria derrota', () async {
      final (a, b) = await played(a: 5, b: 9, aGivesUp: true, bGivesUp: true);
      expect(a.outcome, DuelOutcome.nobodyFinished);
      expect(b.outcome, DuelOutcome.nobodyFinished);
      expect(a.scoreAfter, (mine: 0, theirs: 0));
      await counted(ana, 0, 1);
      await counted(bruno, 0, 1);
    });

    test('erro aparece e não soma tempo', () async {
      final id = await invited();
      await ana.play(id, 100, mistakes: 9);
      await bruno.play(id, 101);
      await bruno.accept(await ana.report(id));
      final duel = await bruno.duel(id);
      expect(
        duel.theirs,
        const DuelResult(time: Duration(seconds: 100), mistakes: 9),
      );
      expect(duel.outcome, DuelOutcome.lost);
    });

    test('ler o mesmo resultado de novo conta uma vez', () async {
      final id = await invited();
      await ana.play(id, 100);
      await bruno.play(id, 101);
      final report = await bruno.report(id);
      for (var i = 0; i < 3; i++) {
        expect(await ana.accept(report), id);
        ana.restart();
      }
      await counted(ana, 1, 0);
    });

    test('app morto entre somar e anotar: não soma de novo', () async {
      final id = await invited();
      await ana.play(id, 100);
      await bruno.play(id, 101);
      await ana.accept(await bruno.report(id));
      // Volta o arquivo dos duelos ao instante antes da anotação.
      final text = ana.duelsFile.readAsStringSync();
      expect(text, contains('"counted":true'));
      ana.duelsFile.writeAsStringSync(text.replaceFirst(',"counted":true', ''));
      ana.restart();
      expect((await ana.duel(id)).counted, isTrue);
      await counted(ana, 1, 0);
    });

    test('vale o primeiro resultado que chega', () async {
      final id = await invited();
      final carla = DuelPhone(
        Directory.systemTemp.createTempSync('duel_c'),
        name: 'c',
      );
      addTearDown(() => carla.directory.deleteSync(recursive: true));
      await carla.accept(await ana.invite(id));
      await ana.play(id, 100);
      await bruno.play(id, 90);
      await carla.play(id, 200);
      await ana.accept(await bruno.report(id));
      expect(
        await ana.refuse(await carla.report(id)),
        CodeRefusal.alreadyHasResult,
      );
      expect((await ana.duel(id)).outcome, DuelOutcome.lost);
      await counted(ana, 0, 1);
    });

    test('a revanche não troca um resultado já recebido', () async {
      final id = await invited();
      await ana.play(id, 100);
      await bruno.play(id, 90);
      await bruno.accept(await ana.report(id));
      final other = DuelRematch(
        '00000000000000ff',
        level: Difficulty.hard,
        givens: puzzleGivens,
        previous: DuelReport(
          id,
          fromHost: true,
          result: const DuelResult(time: Duration(seconds: 1)),
        ),
      );
      await bruno.accept(DuelCodec.encode(other));
      expect((await bruno.duel(id)).theirs!.time.inSeconds, 100);
      expect((await bruno.duel(id)).outcome, DuelOutcome.won);
      await counted(bruno, 1, 0);
    });

    test('resultado que chega antes de jogar espera', () async {
      final id = await invited();
      await bruno.play(id, 90);
      expect(await ana.accept(await bruno.report(id)), id);
      expect((await ana.duel(id)).state, DuelState.ready);
      expect((await ana.duel(id)).outcome, isNull);
      await ana.play(id, 80);
      expect((await ana.duel(id)).outcome, DuelOutcome.won);
      await counted(ana, 1, 0);
    });

    test('sem o outro resultado, só o tempo e a desistência contam', () async {
      final id = await ana.create();
      await ana.play(id, 100);
      await counted(ana, 0, 0);
      expect((await ana.stats).duels.best[Difficulty.hard]!.inSeconds, 100);
      expect((await ana.stats)[Difficulty.hard].completed, 0);
      await ana.play(await ana.create(), 5, gaveUp: true);
      await counted(ana, 0, 1);
    });
  });

  group('códigos recusados', () {
    test('o próprio código e o de um duelo desconhecido', () async {
      final id = await invited();
      expect(await ana.refuse(await ana.invite(id)), CodeRefusal.own);
      await ana.play(id, 10);
      expect(await ana.refuse(await ana.report(id)), CodeRefusal.own);
      final report = await ana.report(id);
      await bruno.actions.hide(id);
      expect(await bruno.accept(report), id);
      expect(
        await DuelPhone(Directory('${ana.directory.path}/outro'))
            .refuse(report),
        CodeRefusal.unknownDuel,
      );
    });

    test('tabuleiros que só o resolvedor recusa', () async {
      final many = List.of(puzzleGivens)..fillRange(0, 27, 0);
      final none = List.of(puzzleGivens)..[2] = 1;
      // Uma busca maior que o limite de passos.
      final hard = [
        for (final c
            in '.....5.8....6.1.43..........1.5........1.6...'
                    '3.......553.....61........4.........'
                .split(''))
          int.tryParse(c) ?? 0,
      ];
      for (final givens in [many, none, hard]) {
        expect(DuelCodec.looksPlayable(givens), isTrue);
        final invite = DuelInvite(
          '00000000000000ff',
          level: Difficulty.easy,
          givens: givens,
        );
        final watch = Stopwatch()..start();
        expect(
          await ana.refuse(DuelCodec.encode(invite)),
          CodeRefusal.badPuzzle,
        );
        expect(watch.elapsed, lessThan(const Duration(seconds: 5)));
      }
      expect(ana.duelsFile.existsSync(), isFalse);
    });

    test('cada motivo tem a sua resposta e nada é gravado', () async {
      final two = List.of(puzzleGivens)..fillRange(0, 40, 0);
      final invite = DuelInvite(
        '00000000000000ff',
        level: Difficulty.easy,
        givens: two,
      );
      expect(await ana.refuse(''), CodeRefusal.notFound);
      expect(await ana.refuse('x' * 5000), CodeRefusal.notFound);
      expect(await ana.refuse(DuelCodec.encode(invite)), CodeRefusal.badPuzzle);
      expect(ana.duelsFile.existsSync(), isFalse);
    });
  });

  group('revanche', () {
    test('três rodadas, com duas mensagens por rodada', () async {
      var messages = 0;
      Future<String> send(Future<String> text) {
        messages++;
        return text;
      }

      // Rodada 1: convite de Ana e resultado de Bruno.
      var id = await ana.create(Difficulty.expert);
      await bruno.accept(await send(ana.invite(id)));
      await ana.play(id, 100);
      await bruno.play(id, 200);
      await ana.accept(await send(bruno.report(id)));
      expect(messages, 2);

      final rounds = [
        (a: 300, b: 200, score: (mine: 1, theirs: 1)),
        (a: 50, b: 200, score: (mine: 2, theirs: 1)),
      ];
      for (final round in rounds) {
        final next = await ana.rematch(id);
        // Bruno vê primeiro quem venceu, e já tem a revanche.
        expect(await bruno.accept(await send(ana.invite(next))), id);
        expect((await bruno.duel(id)).outcome, isNotNull);
        expect((await bruno.book).rematchOf(id)!.id, next);
        expect((await bruno.duel(next)).level, Difficulty.expert);
        ana.restart();
        bruno.restart();
        await bruno.play(next, round.b);
        await ana.play(next, round.a);
        await ana.accept(await send(bruno.report(next)));
        expect((await ana.duel(next)).scoreAfter, round.score);
        id = next;
      }
      expect(messages, 6);
      await bruno.accept(await ana.report(id));
      expect((await bruno.duel(id)).scoreAfter, (mine: 1, theirs: 2));
      final (a, b) = (await ana.stats, await bruno.stats);
      expect((a.duels.won, a.duels.lost), (2, 1));
      expect((b.duels.won, b.duels.lost), (1, 2));
    });

    test('o placar é só o número atual, sem histórico', () async {
      final id = await invited();
      await ana.play(id, 100);
      await bruno.play(id, 200);
      await ana.accept(await bruno.report(id));
      final next = await ana.rematch(id);
      final saved = (ana.json['duels']! as List).last as Map;
      expect(saved['id'], next);
      expect(saved['score'], [1, 0]);
      final stats = jsonDecode(
        File('${ana.directory.path}/stats.json').readAsStringSync(),
      ) as Map;
      expect((stats['duels'] as Map).keys, ['won', 'lost', 'best', 'recent']);
      // Um convite novo começa do zero.
      expect((await ana.duel(await ana.create())).score, (mine: 0, theirs: 0));
    });

    test('só depois dos dois resultados, e uma só', () async {
      final id = await invited();
      await ana.play(id, 100);
      expect((await ana.actions.rematch(id)).isOk, isFalse);
      await bruno.play(id, 200);
      await ana.accept(await bruno.report(id));
      final all = await Future.wait([ana.rematch(id), ana.rematch(id)]);
      expect(all.first, all.last);
      expect((await ana.book).duels, hasLength(2));
    });

    group('duas ao mesmo tempo', () {
      late String fromAna;
      late String fromBruno;

      setUp(() async {
        final id = await invited();
        await ana.play(id, 100);
        await bruno.play(id, 200);
        await ana.accept(await bruno.report(id));
        await bruno.accept(await ana.report(id));
        // O identificador de Ana é o menor.
        fromAna = await ana.rematch(id);
        fromBruno = await bruno.rematch(id);
      });

      Future<KeptRematch?> read(DuelPhone phone, String text) async =>
          (await phone.actions.receive(text) as CodeAccepted).rematch;

      test('nenhuma começou: a de menor identificador', () async {
        for (final anaReadsFirst in [true, false]) {
          Future<void> anaReads() async => expect(
            await read(ana, await bruno.invite(fromBruno)),
            KeptRematch.mine,
          );
          if (anaReadsFirst) await anaReads();
          if (!anaReadsFirst) {
            expect(
              await read(bruno, await ana.invite(fromAna)),
              KeptRematch.theirs,
            );
            await anaReads();
          }
        }
        for (final phone in [ana, bruno]) {
          final book = await phone.book;
          expect(book.rematchOf(book.duels.first.id)!.id, fromAna);
        }
        expect((await bruno.duel(fromBruno)).hidden, isTrue);
        expect((await bruno.duel(fromAna)).score, (mine: 0, theirs: 1));
      });

      test('só uma começou: ela, mesmo com o maior identificador', () async {
        final old = await bruno.invite(fromBruno);
        await bruno.actions.start(fromBruno);
        // Antes de começar, o código de Bruno ainda não dizia isso.
        expect(await read(ana, old), KeptRematch.mine);
        expect(await read(bruno, await ana.invite(fromAna)), KeptRematch.mine);
        expect(
          await read(ana, await bruno.invite(fromBruno)),
          KeptRematch.theirs,
        );
        final book = await ana.book;
        expect(book.rematchOf(book.duels.first.id)!.id, fromBruno);
      });

      test('as duas começaram: avisa e não muda nada', () async {
        await ana.actions.start(fromAna);
        await bruno.actions.start(fromBruno);
        final before = await ana.book;
        expect(
          await ana.refuse(await bruno.invite(fromBruno)),
          CodeRefusal.bothRematchesStarted,
        );
        expect(
          await bruno.refuse(await ana.invite(fromAna)),
          CodeRefusal.bothRematchesStarted,
        );
        expect(await ana.book, before);
      });
    });

    test('sem o duelo anterior, a revanche vale como convite', () async {
      final id = await invited();
      await ana.play(id, 100);
      await bruno.play(id, 200);
      await ana.accept(await bruno.report(id));
      final next = await ana.rematch(id);
      final message = await ana.invite(next);
      bruno.duelsFile.deleteSync();
      bruno.restart();
      expect(await bruno.accept(message), next);
      expect((await bruno.duel(next)).score, (mine: 0, theirs: 0));
    });
  });

  group('partida', () {
    test('continua de onde parou, e a de outro duelo não entra', () async {
      final id = await ana.create();
      await ana.actions.start(id);
      ana.clock.advance(Duel.countdown);
      final opened = (await ana.actions.resume(id)).valueOrNull!;
      expect(opened.elapsed, Duration.zero);
      expect(opened.session.solution, puzzleSolution);
      final moved = opened.session.applyMove(
        opened.session.board.placeAndClearPeerNotes(2, 4),
      );
      await TimedDuelGame(ana.actions.duels, ana.clock, id).save(moved);
      ana.restart();
      final again = (await ana.actions.resume(id)).valueOrNull!;
      expect(again.session.board, moved.board);

      // Um arquivo de outro tabuleiro, ou ilegível, é ignorado.
      await ana.actions.duels.game.save(almostSolved());
      expect(
        (await ana.actions.resume(id)).valueOrNull!.session.board,
        opened.session.board,
      );
      ana.gameFile.writeAsStringSync('{');
      ana.restart();
      ana.clock.advance(_minute);
      final empty = (await ana.actions.resume(id)).valueOrNull!;
      expect(empty.session.board, opened.session.board);
      expect(empty.elapsed, _minute);
    });

    test('uma gravação atrasada não revive um duelo encerrado', () async {
      final id = await ana.create();
      await ana.actions.start(id);
      await ana.actions.giveUp(id, mistakes: 0);
      await TimedDuelGame(ana.actions.duels, ana.clock, id).save(newSession());
      expect(ana.gameFile.existsSync(), isFalse);
      expect((await ana.duel(id)).state, DuelState.done);
      expect((await ana.actions.resume(id)).valueOrNull, isNull);
    });
  });

  group('arquivo', () {
    test('ilegível: cópia, recomeço e um aviso', () async {
      await ana.create();
      ana.duelsFile.writeAsStringSync('{"schemaVersion": 9}');
      ana.restart();
      expect((await ana.book).restarted, isTrue);
      expect(
        File('${ana.directory.path}/duels.unreadable.json').existsSync(),
        isTrue,
      );
      // O aviso dura até a tela dos duelos ser vista.
      ana.restart();
      expect((await ana.book).restarted, isTrue);
      await ana.actions.acknowledgeRestart();
      ana.restart();
      expect((await ana.book).restarted, isFalse);
    });

    test('incoerente é ilegível', () async {
      final id = await ana.create();
      final good = ana.duelsFile.readAsStringSync();
      for (final (from, to) in [
        ('"state":"ready"', '"state":"done"'),
        ('"role":"host"', '"role":"x"'),
        (id, 'zz'),
        ('"score":[0,0]', '"score":[0]'),
        (puzzleGivens.join(), '1' * 81),
        ('"used":[]', '"used":1'),
      ]) {
        expect(good, contains(from));
        ana.duelsFile.writeAsStringSync(good.replaceFirst(from, to));
        ana.restart();
        expect((await ana.book).restarted, isTrue, reason: '$from → $to');
        ana.duelsFile.deleteSync();
      }
    });

    test('ida e volta de um duelo com tudo preenchido', () async {
      final id = await invited();
      await bruno.play(id, 90, mistakes: 3, gaveUp: true);
      await ana.accept(await bruno.report(id));
      await ana.actions.start(id);
      ana.clock.reboot();
      final before = await ana.book;
      ana.restart();
      expect(await ana.book, before);
      expect(before[id]!.timer!.approximate, isTrue);
      expect(ana.json['used']! as List, [id]);
    });
  });

  test('sem nenhum duelo, nenhum arquivo aparece', () async {
    await ana.book;
    expect(ana.directory.listSync(), isEmpty);
  });
}
