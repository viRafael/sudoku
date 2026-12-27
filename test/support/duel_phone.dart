import 'dart:convert';
import 'dart:io';

import 'package:sudoku/data/repositories/file_duel_repository.dart';
import 'package:sudoku/data/repositories/file_stats_repository.dart';
import 'package:sudoku/data/services/engine_puzzle_checker.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/services/boot_clock.dart';
import 'package:sudoku/domain/services/duel_codec.dart';
import 'package:sudoku/domain/usecases/duel_actions.dart';

import 'fakes.dart';

/// Os relógios de um aparelho, que só andam quando o teste manda.
class FakeBootClock implements BootClock {
  DateTime wall = DateTime.utc(2026, 12, 27, 12);
  Duration boot = const Duration(hours: 24);
  int bootCount = 41;
  bool fail = false;
  int reads = 0;

  void advance(Duration d) {
    wall = wall.add(d);
    boot += d;
  }

  /// Desliga e liga de novo, ficando desligado por [off].
  void reboot({Duration off = const Duration(seconds: 40)}) {
    wall = wall.add(off);
    boot = const Duration(seconds: 20);
    bootCount++;
  }

  @override
  Future<BootReading> now() async {
    reads++;
    if (fail) throw StateError('relógio');
    return BootReading(wall: wall, boot: boot, bootCount: bootCount);
  }
}

/// Um celular de verdade nos testes: arquivos, estatísticas e relógio próprios.
class DuelPhone {
  new(this.directory, {this.name = 'a'}) {
    restart();
  }

  final Directory directory;
  final String name;
  final clock = FakeBootClock();
  final generator = FakePuzzleGenerator();
  late DuelActions actions;
  var _ids = 0;

  /// Fecha o app e abre de novo: só o que está nos arquivos continua.
  void restart() => actions = DuelActions(
    duels: FileDuelRepository(directory),
    stats: FileStatsRepository(directory),
    generator: generator,
    checker: const EnginePuzzleChecker(useIsolate: false),
    clock: clock,
    newId: () => '$name${(++_ids).toString().padLeft(15, '0')}',
  );

  File get duelsFile => File('${directory.path}/duels.json');
  File get gameFile => File('${directory.path}/duel_game.json');

  Map<String, Object?> get json =>
      jsonDecode(duelsFile.readAsStringSync()) as Map<String, Object?>;

  Future<DuelBook> get book async => (await actions.open()).valueOrNull!;

  Future<Duel> duel(String id) async => (await book)[id]!;

  Future<GameStats> get stats async =>
      (await FileStatsRepository(directory).load()).valueOrNull!;

  Future<String> create([Difficulty level = Difficulty.hard]) async =>
      (await actions.create(level)).valueOrNull!;

  Future<String> rematch(String id) async =>
      (await actions.rematch(id)).valueOrNull!;

  /// A mensagem com o convite, ou a revanche, do duelo [id].
  Future<String> invite(String id) async =>
      'Copie:\n${DuelCodec.encode(DuelActions.inviteOf(await book, id)!)}';

  /// A mensagem com o resultado do duelo [id].
  Future<String> report(String id) async =>
      DuelCodec.encode((await duel(id)).report!);

  /// Lê um código que precisa ser aceito e devolve o duelo a abrir.
  Future<String> accept(String text) async =>
      (await actions.receive(text) as CodeAccepted).id;

  Future<CodeRefusal> refuse(String text) async =>
      (await actions.receive(text) as CodeRefused).reason;

  /// Joga do "Pronto" ao fim em [seconds].
  Future<void> play(
    String id,
    int seconds, {
    int mistakes = 0,
    bool gaveUp = false,
  }) async {
    final outcome = await actions.start(id);
    if (outcome != StartOutcome.started) throw StateError('$outcome');
    clock.advance(Duel.countdown + Duration(seconds: seconds));
    await actions.finish(id, mistakes: mistakes, gaveUp: gaveUp);
  }
}
