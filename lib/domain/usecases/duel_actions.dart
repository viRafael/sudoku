import 'dart:async';
import 'dart:developer' as developer;
import 'dart:math';

import 'package:meta/meta.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/entities/duel_code.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/repositories/duel_repository.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/repositories/stats_repository.dart';
import 'package:sudoku/domain/services/boot_clock.dart';
import 'package:sudoku/domain/services/duel_codec.dart';
import 'package:sudoku/domain/services/puzzle_checker.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';

/// O que um texto colado provocou.
sealed class ReceivedCode {
  const new();
}

/// O texto não serve, ou serve e não muda nada: a tela só avisa.
final class CodeRefused extends ReceivedCode {
  const new(this.reason);

  final CodeRefusal reason;
}

enum CodeRefusal {
  notFound,
  newer,
  badPuzzle,

  /// O código saiu deste aparelho.
  own,

  /// Resultado de um duelo que não está neste aparelho.
  unknownDuel,

  /// Convite de um duelo já jogado e que não está mais guardado.
  alreadyPlayed,

  /// As duas pessoas criaram revanche, e as duas já começaram.
  bothRematchesStarted,

  /// Já havia outro resultado para este duelo. Vale o primeiro.
  alreadyHasResult,

  /// Falha ao ler ou gravar.
  failed,
}

/// O duelo [id] deve ser aberto.
final class CodeAccepted extends ReceivedCode {
  const new(this.id, {this.rematch});

  final String id;

  /// Qual revanche ficou, se as duas pessoas tinham criado uma.
  final KeptRematch? rematch;
}

/// `mine`: a outra pessoa ainda precisa do código deste aparelho.
enum KeptRematch { mine, theirs }

enum StartOutcome {
  started,

  /// Este duelo já começou ou já terminou.
  alreadyStarted,

  /// Outro duelo está em andamento.
  busy,

  /// Não deu para gravar o começo: a tentativa continua valendo.
  failed,
}

/// A partida de um duelo em andamento.
@immutable
final class OpenedDuel {
  const new(this.duel, this.session, this.elapsed);

  final Duel duel;
  final GameSession session;

  /// Negativo durante a contagem regressiva.
  final Duration elapsed;
}

/// Tudo o que muda um duelo: convite, código recebido, começo, fim e revanche.
class DuelActions {
  const new({
    required this.duels,
    required this.stats,
    required this.generator,
    required this.checker,
    required this.clock,
    this.newId = randomId,
  });

  final DuelRepository duels;
  final StatsRepository stats;
  final PuzzleGenerator generator;
  final PuzzleChecker checker;
  final BootClock clock;
  final String Function() newId;

  /// 64 bits ao acaso, em hexadecimal.
  static String randomId() {
    final random = Random.secure();
    return [for (var i = 0; i < 16; i++) random.nextInt(16).toRadixString(16)]
        .join();
  }

  /// Lê os duelos. Encerra o que passou do prazo e soma nas estatísticas o que
  /// tiver ficado de fora.
  Future<Result<DuelBook>> open() async {
    final loaded = await duels.load();
    if (loaded.valueOrNull?.playing == null) {
      if (loaded case Ok(:final value)) await _count(value);
      return await duels.load();
    }
    final advanced = await duels.update(
      (book) async => await _advance(book, await clock.now()),
    );
    if (advanced case Ok(:final value)) {
      if (value.playing == null) await duels.game.clear();
      await _count(value);
      return await duels.load();
    }
    // Sem o relógio, o duelo continua como está.
    return loaded;
  }

  Future<DuelBook> _advance(DuelBook book, BootReading now) async {
    final duel = book.playing;
    // Os erros estão no tabuleiro guardado, que só é lido quando o prazo acaba.
    if (duel == null || duel.timer!.elapsed(now) < Duel.limit) {
      return book.advance(now);
    }
    final saved = (await duels.game.load()).valueOrNull;
    return book.advance(
      now,
      mistakes: _belongs(saved, duel) ? saved!.mistakes : 0,
    );
  }

  /// Cria um convite do nível [level]. Devolve o identificador do duelo.
  Future<Result<String>> create(Difficulty level) async {
    try {
      final givens = await _newPuzzle(level);
      final id = newId();
      final result = await duels.update(
        (book) => book.put(
          Duel(id: id, role: DuelRole.host, level: level, givens: givens),
        ),
      );
      return result.isOk ? Ok(id) : _failure(result);
    } on Object catch (e, st) {
      return Err(e, st);
    }
  }

  /// Cria a revanche do duelo [id], já terminado nos dois aparelhos. Se ela já
  /// existe, devolve a mesma.
  Future<Result<String>> rematch(String id) async {
    try {
      final loaded = await duels.load();
      final existing = loaded.valueOrNull?.rematchOf(id);
      if (existing != null) return Ok(existing.id);
      final level = loaded.valueOrNull?[id]?.level;
      if (level == null) return Err(StateError('duelo ausente: $id'));
      final givens = await _newPuzzle(level);
      var rematchId = newId();
      final result = await duels.update((book) {
        final previous = book[id];
        if (previous?.outcome == null) throw StateError('falta resultado: $id');
        // Um segundo toque enquanto o tabuleiro era gerado.
        if (book.rematchOf(id) case final existing?) {
          rematchId = existing.id;
          return book;
        }
        return book.put(
          Duel(
            id: rematchId,
            role: DuelRole.host,
            level: level,
            givens: givens,
            previous: id,
            score: previous!.scoreAfter,
          ),
        );
      });
      return result.isOk ? Ok(rematchId) : _failure(result);
    } on Object catch (e, st) {
      return Err(e, st);
    }
  }

  /// Gera um tabuleiro que a outra pessoa vai conseguir conferir.
  Future<List<int>> _newPuzzle(Difficulty level) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      final puzzle = await generator.generate(level);
      if (await checker.solve(puzzle.givens) != null) return puzzle.givens;
    }
    throw StateError('nenhum tabuleiro conferível');
  }

  /// O convite do duelo [id], ou a revanche com o resultado do duelo anterior.
  static DuelCode? inviteOf(DuelBook book, String id) {
    final duel = book[id];
    if (duel == null || !duel.isHost) return null;
    final previous = switch (duel.previous) {
      final previous? => book[previous]?.report,
      null => null,
    };
    return previous == null
        ? DuelInvite(id, level: duel.level, givens: duel.givens)
        : DuelRematch(
            id,
            level: duel.level,
            givens: duel.givens,
            previous: previous,
            started: duel.started,
          );
  }

  /// Lê um convite, um resultado ou uma revanche de um texto não confiável.
  Future<ReceivedCode> receive(String text) async {
    final DuelCode code;
    try {
      code = DuelCodec.decode(text);
    } on DuelCodeException catch (e) {
      return CodeRefused(switch (e.error) {
        DuelCodeError.notFound => CodeRefusal.notFound,
        DuelCodeError.newer => CodeRefusal.newer,
        DuelCodeError.badPuzzle => CodeRefusal.badPuzzle,
      });
    }
    final received = switch (code) {
      DuelInvite() => await _receiveInvite(code),
      DuelReport() => await _receiveReport(code),
    };
    if (received is CodeAccepted) {
      if ((await duels.load()).valueOrNull case final book?) await _count(book);
    }
    return received;
  }

  Future<ReceivedCode> _receiveInvite(DuelInvite invite) async {
    final loaded = (await duels.load()).valueOrNull;
    if (loaded == null) return const CodeRefused(CodeRefusal.failed);
    if (loaded[invite.id] == null &&
        !loaded.used.contains(invite.id) &&
        await checker.solve(invite.givens) == null) {
      return const CodeRefused(CodeRefusal.badPuzzle);
    }
    final previous = invite is DuelRematch ? invite.previous : null;
    late ReceivedCode received;
    final result = await duels.update((current) {
      final known = current[invite.id];
      if (known != null && known.isHost) {
        received = const CodeRefused(CodeRefusal.own);
        return current;
      }
      if (known == null && current.used.contains(invite.id)) {
        received = const CodeRefused(CodeRefusal.alreadyPlayed);
        return current;
      }
      var book = previous == null ? current : _withReport(current, previous);
      if (known != null) {
        received = CodeAccepted(invite.id);
        return book.put(known.copyWith(hidden: false));
      }
      final before = previous == null ? null : book[previous.id];
      final crossed = before == null ? null : book.rematchOf(before.id);
      if (crossed != null) {
        // As duas pessoas criaram revanche: vale a que já começou ou, se
        // nenhuma começou, a de menor identificador. Assim os dois aparelhos
        // escolhem a mesma, em qualquer ordem de leitura.
        final theirsStarted = invite is DuelRematch && invite.started;
        if (crossed.started && theirsStarted) {
          received = const CodeRefused(CodeRefusal.bothRematchesStarted);
          return book;
        }
        if (crossed.started ||
            (!theirsStarted && crossed.id.compareTo(invite.id) < 0)) {
          received = CodeAccepted(crossed.id, rematch: KeptRematch.mine);
          return book;
        }
        // A outra sai da lista, mas fica guardada, para um resultado dela ainda
        // ter dono.
        book = book.put(crossed.copyWith(hidden: true));
        received = CodeAccepted(invite.id, rematch: KeptRematch.theirs);
      } else {
        // Com o duelo anterior, a pessoa vê primeiro quem venceu.
        received = CodeAccepted(
          before?.outcome == null ? invite.id : before!.id,
        );
      }
      return book.put(
        Duel(
          id: invite.id,
          role: DuelRole.guest,
          level: invite.level,
          givens: invite.givens,
          previous: before?.id,
          score: before?.scoreAfter ?? (mine: 0, theirs: 0),
        ),
      );
    });
    return result.isOk ? received : const CodeRefused(CodeRefusal.failed);
  }

  Future<ReceivedCode> _receiveReport(DuelReport report) async {
    late ReceivedCode received;
    final result = await duels.update((book) {
      final duel = book[report.id];
      if (duel == null) {
        received = const CodeRefused(CodeRefusal.unknownDuel);
        return book;
      }
      if (duel.isHost == report.fromHost) {
        received = const CodeRefused(CodeRefusal.own);
        return book;
      }
      if (duel.theirs != null && duel.theirs != report.result) {
        received = const CodeRefused(CodeRefusal.alreadyHasResult);
        return book;
      }
      received = CodeAccepted(report.id);
      final next = _withReport(book, report);
      return next.put(next[report.id]!.copyWith(hidden: false));
    });
    return result.isOk ? received : const CodeRefused(CodeRefusal.failed);
  }

  /// Anota o resultado da outra pessoa. O primeiro que chega é o que vale.
  static DuelBook _withReport(DuelBook book, DuelReport report) {
    final duel = book[report.id];
    if (duel == null || duel.theirs != null || duel.isHost == report.fromHost) {
      return book;
    }
    return book.put(duel.copyWith(theirs: report.result));
  }

  /// Começa o duelo [id]. A partir daqui a tentativa foi usada, mesmo que o app
  /// feche antes do fim da contagem.
  Future<StartOutcome> start(String id) async {
    var outcome = StartOutcome.failed;
    final result = await duels.update((current) async {
      final now = await clock.now();
      final book = await _advance(current, now);
      final duel = book[id];
      if (duel == null) throw StateError('duelo ausente: $id');
      if (duel.state != DuelState.ready || book.used.contains(id)) {
        outcome = StartOutcome.alreadyStarted;
        return book;
      }
      if (book.playing != null) {
        outcome = StartOutcome.busy;
        return book;
      }
      outcome = StartOutcome.started;
      return book.put(
        duel.copyWith(timer: () => DuelTimer.startAfter(Duel.countdown, now)),
      );
    });
    return result.isOk ? outcome : StartOutcome.failed;
  }

  /// Abre a partida do duelo em andamento, com o tempo de agora. `null` se ele
  /// não está em andamento, inclusive porque o prazo acabou.
  Future<Result<OpenedDuel?>> resume(String id) async {
    final book = await open();
    if (book case Err(:final error, :final stackTrace)) {
      return Err(error, stackTrace);
    }
    final duel = book.valueOrNull?[id];
    final timer = duel?.timer;
    if (duel == null || timer == null) return const Ok(null);
    try {
      final saved = (await duels.game.load()).valueOrNull;
      final session = _belongs(saved, duel)
          ? saved!
          : GameSession.start(
              difficulty: duel.level,
              givens: duel.givens,
              solution: (await checker.solve(duel.givens))!,
            );
      return Ok(OpenedDuel(duel, session, timer.elapsed(await clock.now())));
    } on Object catch (e, st) {
      return Err(e, st);
    }
  }

  /// O arquivo do tabuleiro é um só: confere se ele é mesmo deste duelo.
  static bool _belongs(GameSession? saved, Duel duel) {
    if (saved == null || saved.isCompleted) return false;
    if (saved.difficulty != duel.level) return false;
    for (var i = 0; i < duel.givens.length; i++) {
      final cell = saved.board[i];
      if ((cell.isGiven ? cell.value : 0) != duel.givens[i]) return false;
    }
    return true;
  }

  /// Tempo do duelo [id] agora, ou `null` se ele não está em andamento.
  Future<Duration?> elapsed(String id) async {
    final timer = (await duels.load()).valueOrNull?[id]?.timer;
    return timer?.elapsed(await clock.now());
  }

  /// Encerra o duelo [id] neste aparelho, com o tempo do relógio do aparelho.
  Future<Result<void>> finish(
    String id, {
    required int mistakes,
    bool gaveUp = false,
  }) async {
    final result = await duels.update((book) async {
      final now = await clock.now();
      final duel = book[id];
      return duel == null
          ? book
          : book.put(duel.finish(now, mistakes: mistakes, gaveUp: gaveUp));
    });
    if (result case Ok(:final value)) await _count(value);
    return result;
  }

  Future<Result<void>> giveUp(String id, {required int mistakes}) async {
    final result = await finish(id, mistakes: mistakes, gaveUp: true);
    if (result.isOk) await duels.game.clear();
    return result;
  }

  /// Tira o duelo [id] da lista. O convite dele não vira um duelo novo.
  Future<Result<void>> hide(String id) => _edit(
    id,
    (duel) => duel.state == DuelState.playing
        ? duel
        : duel.copyWith(hidden: true, unseen: false),
  );

  /// A pessoa abriu o resultado do duelo [id].
  Future<Result<void>> seen(String id) =>
      _edit(id, (duel) => duel.copyWith(unseen: false));

  Future<Result<void>> acknowledgeRestart() =>
      duels.update((book) => book.acknowledged());

  Future<Result<void>> _edit(String id, Duel Function(Duel) change) =>
      duels.update((book) {
        final duel = book[id];
        return duel == null ? book : book.put(change(duel));
      });

  /// Soma nas estatísticas o que ainda não foi somado. Se falhar, a próxima
  /// abertura tenta de novo.
  Future<void> _count(DuelBook book) async {
    for (final duel in book.duels) {
      if (duel.mine == null || duel.counted) continue;
      final result = await stats.update((s) => s.recordDuel(duel));
      if (result case Err(:final error)) {
        developer.log('duelo não somado', name: 'sudoku.duel', error: error);
        continue;
      }
      if (duel.wonForStats != null || duel.outcome != null) {
        await _edit(duel.id, (d) => d.copyWith(counted: true));
      }
    }
  }

  static Err<String> _failure(Result<Object?> result) => switch (result) {
    Err(:final error, :final stackTrace) => Err(error, stackTrace),
    Ok() => Err(StateError('sem falha')),
  };
}

/// A partida de um duelo no arquivo dela. Cada gravação guarda também o tempo,
/// que é de onde ele continua se o aparelho reiniciar.
class TimedDuelGame implements GameRepository {
  const new(this._duels, this._clock, this._id);

  final DuelRepository _duels;
  final BootClock _clock;
  final String _id;

  @override
  Future<Result<GameSession?>> load() => _duels.game.load();

  @override
  Future<Result<void>> save(GameSession session) async {
    var playing = true;
    await _duels.update((book) async {
      final duel = book[_id];
      final timer = duel?.timer;
      playing = timer != null;
      if (duel == null || timer == null) return book;
      final marked = timer.mark(await _clock.now());
      return book.put(duel.copyWith(timer: () => marked));
    });
    // Uma jogada que esperava para ser gravada não traz de volta um duelo já
    // encerrado.
    return playing ? await _duels.game.save(session) : const Ok(null);
  }

  @override
  Future<Result<void>> clear() => _duels.game.clear();
}
