import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/cell.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/entities/variant.dart';
import 'package:sudoku/domain/services/technique_finder.dart';
import 'package:sudoku/domain/usecases/complete_game.dart';
import 'package:sudoku/domain/usecases/erase_entry.dart';
import 'package:sudoku/domain/usecases/fill_notes.dart';
import 'package:sudoku/domain/usecases/find_hint.dart';
import 'package:sudoku/domain/usecases/load_settings.dart';
import 'package:sudoku/domain/usecases/open_stats.dart';
import 'package:sudoku/domain/usecases/pause_game.dart';
import 'package:sudoku/domain/usecases/place_number.dart';
import 'package:sudoku/domain/usecases/redo_move.dart';
import 'package:sudoku/domain/usecases/request_hint.dart';
import 'package:sudoku/domain/usecases/resume_game.dart';
import 'package:sudoku/domain/usecases/resume_saved_game.dart';
import 'package:sudoku/domain/usecases/save_game.dart';
import 'package:sudoku/domain/usecases/start_new_game.dart';
import 'package:sudoku/domain/usecases/toggle_note.dart';
import 'package:sudoku/domain/usecases/undo_move.dart';
import 'package:sudoku/domain/usecases/update_settings.dart';

import '../support/fakes.dart';

// Célula 2 está vazia no puzzle e vale 4 na solução.
const empty = 2;
const answer = 4;
const given = 0; // pista 5

/// Valor errado para a célula [i]: qualquer um diferente da solução.
int wrongValueAt(GameSession s, int i) => s.solution[i] == 1 ? 2 : 1;

/// Só um número cabe em [i], ou [i] é o único lugar de algum número numa
/// linha, coluna ou bloco (olhando os números do tabuleiro).
bool isDeducible(GameSession s, int i) {
  Set<int> cands(int k) => {
    for (var v = 1; v <= 9; v++)
      if (!Variant.classic.peersOf(k).any((p) => s.board[p].value == v)) v,
  };
  if (cands(i).length == 1) return true;
  final units = <bool Function(int)>[
    (k) => Variant.classic.rowOf(k) == Variant.classic.rowOf(i),
    (k) => Variant.classic.colOf(k) == Variant.classic.colOf(i),
    (k) => Variant.classic.boxOf(k) == Variant.classic.boxOf(i),
  ];
  for (final v in cands(i)) {
    for (final inUnit in units) {
      final spots = [
        for (var k = 0; k < 81; k++)
          if (inUnit(k) && s.board[k].isEmpty && cands(k).contains(v)) k,
      ];
      if (spots.length == 1) return true;
    }
  }
  return false;
}

class _NoFinder implements TechniqueFinder {
  const new();

  @override
  LogicHint? explain(List<int> values, {Variant variant = Variant.classic}) =>
      null;
}

void main() {
  const place = PlaceNumber();
  const note = ToggleNote();
  const erase = EraseEntry();
  const undo = UndoMove();
  const redo = RedoMove();
  const hint = RequestHint();
  const pause = PauseGame();
  const resume = ResumeGame();

  group('PlaceNumber', () {
    test('número correto entra sem erro', () {
      final s = place(newSession(), empty, answer);
      expect(s.board[empty].value, answer);
      expect(s.mistakes, 0);
      expect(s.canUndo, isTrue);
    });

    test('tira o número do rascunho dos vizinhos, numa jogada só', () {
      var s = newSession();
      final peers = Variant.classic
          .peersOf(empty)
          .where((i) => s.board[i].isEmpty);
      final far = List.generate(81, (i) => i).firstWhere(
        (i) =>
            i != empty &&
            s.board[i].isEmpty &&
            !Variant.classic.sharesUnit(i, empty),
      );
      for (final p in [...peers, far]) {
        s = note(s, p, answer);
      }
      final placed = place(s, empty, answer);
      for (final p in peers) {
        expect(placed.board[p].hasNote(answer), isFalse);
      }
      expect(
        placed.board[far].hasNote(answer),
        isTrue,
        reason: 'fora da unidade',
      );
      expect(undo(placed).board, s.board, reason: 'um desfazer traz tudo');
    });

    test('número errado entra, conta erro e pode ser trocado', () {
      var s = place(newSession(), empty, 1);
      expect(s.board[empty].value, 1);
      expect(s.mistakes, 1);
      expect(s.isMistakeAt(empty), isTrue);
      s = place(s, empty, 2);
      expect(s.mistakes, 2, reason: 'erros não têm limite');
      s = place(s, empty, answer);
      expect(s.mistakes, 2);
      expect(s.isMistakeAt(empty), isFalse);
    });

    test('repetir o mesmo número não conta de novo', () {
      final s = place(newSession(), empty, 1);
      expect(place(s, empty, 1), same(s));
    });

    test('sobrescreve o rascunho', () {
      var s = note(newSession(), empty, 1);
      s = note(s, empty, 2);
      s = place(s, empty, answer);
      expect(s.board[empty], const Cell(value: answer));
    });

    test('pista não muda', () {
      final s = newSession();
      expect(place(s, given, 3), same(s));
    });

    test('nada muda com a partida pausada', () {
      final s = pause(newSession(), Duration.zero);
      expect(place(s, empty, answer), same(s));
    });

    test('rejeita número fora de 1 a 9', () {
      expect(() => place(newSession(), empty, 0), throwsRangeError);
    });

    test('a última célula correta conclui a partida', () {
      final s = place(almostSolved(), 2, 4);
      expect(s.isCompleted, isTrue);
      expect(place(s, 2, 1), same(s), reason: 'concluída não muda');
    });
  });

  group('ToggleNote', () {
    test('qualquer célula vazia aceita os nove candidatos', () {
      var s = newSession();
      for (var n = 1; n <= 9; n++) {
        s = note(s, empty, n);
      }
      expect(s.board[empty].noteList, [1, 2, 3, 4, 5, 6, 7, 8, 9]);
      s = note(s, empty, 5);
      expect(s.board[empty].hasNote(5), isFalse);
    });

    test('células com número ou pistas não recebem anotação', () {
      final s = place(newSession(), empty, answer);
      expect(note(s, empty, 1), same(s));
      expect(note(s, given, 1), same(s));
    });

    test('anotação não conta erro', () {
      expect(note(newSession(), empty, 9).mistakes, 0);
    });
  });

  group('FillNotes', () {
    const fill = FillNotes();

    test('anota em cada célula vazia o que cabe nela, num passo só', () {
      final s = place(note(newSession(), 2, 9), 3, 2);
      final filled = fill(s);
      for (var i = 0; i < Variant.classic.cellCount; i++) {
        final cell = filled.board[i];
        if (!s.board[i].isEmpty) {
          expect(cell, s.board[i]);
          continue;
        }
        expect(cell.noteList, [
          for (var v = 1; v <= 9; v++)
            if (!Variant.classic.peersOf(i).any((p) => s.board[p].value == v))
              v,
        ]);
      }
      expect(filled.mistakes, s.mistakes);
      expect(undo(filled).board, s.board);
      expect(fill(filled), same(filled), reason: 'nada a mudar');
      expect(filled.invariantViolation(), isNull);
    });

    test('nada muda com a partida pausada', () {
      final s = pause(newSession(), Duration.zero);
      expect(fill(s), same(s));
    });
  });

  group('EraseEntry', () {
    test('apaga número definitivo, mantendo os erros', () {
      var s = place(newSession(), empty, 1);
      s = erase(s, empty);
      expect(s.board[empty], Cell.empty);
      expect(s.mistakes, 1);
    });

    test('apaga rascunho', () {
      var s = note(newSession(), empty, 3);
      s = erase(s, empty);
      expect(s.board[empty].hasNotes, isFalse);
    });

    test('não apaga pistas nem gera jogada vazia', () {
      final s = newSession();
      expect(erase(s, given), same(s));
      expect(erase(s, empty), same(s));
    });
  });

  group('UndoMove e RedoMove', () {
    test('desfazem e refazem em sequência, sem limite', () {
      var s = newSession();
      final start = s.board;
      for (var n = 1; n <= 9; n++) {
        s = note(s, empty, n);
      }
      s = place(s, empty, 1);
      final end = s.board;
      for (var i = 0; i < 10; i++) {
        s = undo(s);
      }
      expect(s.board, start);
      expect(s.canUndo, isFalse);
      expect(undo(s), same(s));
      for (var i = 0; i < 10; i++) {
        s = redo(s);
      }
      expect(s.board, end);
      expect(s.canRedo, isFalse);
      expect(redo(s), same(s));
    });

    test('desfazer não devolve erros já contados', () {
      var s = place(newSession(), empty, 1);
      s = undo(s);
      expect(s.board[empty], Cell.empty);
      expect(s.mistakes, 1);
    });

    test('jogada nova descarta o refazer', () {
      var s = place(newSession(), empty, 1);
      s = undo(s);
      expect(s.canRedo, isTrue);
      s = place(s, empty, answer);
      expect(s.canRedo, isFalse);
    });
  });

  group('RequestHint', () {
    test('revela a célula selecionada vazia', () {
      final r = hint(newSession(), selected: empty);
      expect(r.index, empty);
      expect(r.session.board[empty].value, answer);
      expect(r.session.mistakes, 0);
      expect(r.session.canUndo, isTrue);
    });

    test('corrige a célula selecionada errada', () {
      final s = place(newSession(), empty, 1);
      final r = hint(s, selected: empty);
      expect(r.session.board[empty].value, answer);
      expect(r.session.mistakes, 1);
    });

    test('sem seleção útil, revela uma célula dedutível agora', () {
      final s = newSession();
      final r1 = hint(s);
      final index = r1.index!;
      expect(s.board[index].isEmpty, isTrue);
      expect(r1.session.board[index].value, s.solution[index]);
      // A célula revelada tem um só candidato, ou é o único lugar do número
      // em alguma unidade: dá para deduzir sem chutar.
      expect(isDeducible(s, index), isTrue);
      expect(hint(s, selected: given).index, index);
    });

    test('sem seleção útil, corrige primeiro um número errado', () {
      var s = newSession();
      s = place(s, 40, wrongValueAt(s, 40));
      expect(hint(s).index, 40);
    });

    test('conta as dicas e limpa o rascunho dos vizinhos', () {
      var s = newSession();
      final value = s.solution[empty];
      final peer = Variant.classic
          .peersOf(empty)
          .firstWhere((i) => s.board[i].isEmpty);
      s = const ToggleNote()(s, peer, value);
      final r = hint(s, selected: empty);
      expect(r.session.hintsUsed, 1);
      expect(r.session.board[peer].hasNote(value), isFalse);
      final undone = const UndoMove()(r.session);
      expect(undone.board[peer].hasNote(value), isTrue);
      expect(undone.hintsUsed, 1, reason: 'dica desfeita continua contando');
    });

    test('a dica da mesma célula conta uma vez só', () {
      final first = hint(newSession(), selected: empty).session;
      final again = hint(const UndoMove()(first), selected: empty).session;
      expect(again.board[empty].value, answer);
      expect(again.hintsUsed, 1);
      expect(hint(again).session.hintsUsed, 2, reason: 'outra célula');
    });

    test('dicas sem limite concluem a partida', () {
      var s = newSession();
      while (!s.isCompleted) {
        s = hint(s).session;
      }
      expect(s.isCompleted, isTrue);
      final r = hint(s);
      expect(r.index, isNull);
      expect(r.session, same(s));
    });

    test('nada muda com a partida pausada', () {
      final s = pause(newSession(), Duration.zero);
      expect(hint(s, selected: empty).index, isNull);
    });
  });

  group('FindHint', () {
    const step = HintStep(
      technique: HintTechnique.nakedSingle,
      units: [18],
      pattern: [empty],
      used: [(cell: empty, value: answer)],
      eliminated: [],
      placement: (cell: empty, value: answer),
    );

    test('um número errado vem antes de qualquer técnica', () {
      final s = place(newSession(), 40, wrongValueAt(newSession(), 40));
      final r = const FindHint(_NoFinder())(s);
      expect(r, isA<MistakeHint>().having((h) => h.cell, 'cell', 40));
    });

    test('pausada ou sem técnica: nada a explicar', () {
      final paused = pause(newSession(), Duration.zero);
      expect(const FindHint(_NoFinder())(paused), isNull);
      expect(const FindHint(_NoFinder())(newSession()), isNull);
    });

    test('os passos precisam acabar num número', () {
      expect(() => LogicHint(const []), throwsArgumentError);
      expect(LogicHint(const [step]).cell, empty);
    });

    test('candidatos: as regras menos o que já foi descartado', () {
      const drop = HintStep(
        technique: HintTechnique.pointing,
        units: [18],
        pattern: [11],
        used: [(cell: 11, value: 2)],
        eliminated: [(cell: empty, value: 1), (cell: empty, value: 2)],
      );
      final h = LogicHint(const [drop, step]);
      final board = newSession().board;
      expect(h.candidatesAt(0, board), {
        11: [2, 4, 7],
        empty: [1, 2, 4],
      });
      expect(h.candidatesAt(1, board), {
        empty: [4],
      });
    });
  });

  group('PauseGame e ResumeGame', () {
    test('pausar soma o tempo em curso uma única vez', () {
      var s = pause(newSession(), const Duration(seconds: 30));
      expect(s.isPaused, isTrue);
      expect(s.elapsed, const Duration(seconds: 30));
      expect(pause(s, const Duration(seconds: 5)), same(s));
      s = resume(s);
      expect(s.isPaused, isFalse);
      s = pause(s, const Duration(seconds: 12));
      expect(s.elapsed, const Duration(seconds: 42));
    });

    test('retomar partida em andamento não muda nada', () {
      final s = newSession();
      expect(resume(s), same(s));
    });
  });

  group('StartNewGame', () {
    test('gera, salva e devolve a partida', () async {
      final generator = FakePuzzleGenerator();
      final repo = FakeGameRepository();
      final result = await StartNewGame(generator, repo)(Difficulty.hard);
      final session = result.valueOrNull!;
      expect(session.difficulty, Difficulty.hard);
      expect(session.board.values, puzzleGivens);
      expect(generator.requested, [Difficulty.hard]);
      expect(repo.stored, session);
    });

    test('falha de geração vira Err', () async {
      final result = await StartNewGame(
        FakePuzzleGenerator(fail: true),
        FakeGameRepository(),
      )(Difficulty.expert);
      expect(result, isA<Err<Object?>>());
    });

    test('falha ao salvar não impede a partida', () async {
      final repo = FakeGameRepository()..failSave = true;
      final result = await StartNewGame(FakePuzzleGenerator(), repo)(
        Difficulty.easy,
      );
      expect(result.isOk, isTrue);
    });
  });

  group('ResumeSavedGame', () {
    test('devolve a partida salva', () async {
      final repo = FakeGameRepository()..stored = newSession();
      expect(await ResumeSavedGame(repo)(), newSession());
    });

    test('sem partida, partida concluída ou leitura falha: null', () async {
      final repo = FakeGameRepository();
      expect(await ResumeSavedGame(repo)(), isNull);
      repo.stored = place(almostSolved(), 2, 4);
      expect(await ResumeSavedGame(repo)(), isNull);
      repo
        ..stored = newSession()
        ..failLoad = true;
      expect(await ResumeSavedGame(repo)(), isNull);
    });
  });

  test('SaveGame grava no repositório', () async {
    final repo = FakeGameRepository();
    final s = place(newSession(), empty, answer);
    expect((await SaveGame(repo)(s)).isOk, isTrue);
    expect(repo.stored, s);
  });

  group('CompleteGame', () {
    test('apaga o salvamento da partida concluída', () async {
      final repo = FakeGameRepository()..stored = almostSolved();
      final done = CompleteGame(repo, FakeStatsRepository())(
        place(almostSolved(), 2, 4),
        Duration.zero,
      );
      expect((await done!.cleared).isOk, isTrue);
      expect(repo.stored, isNull);
    });

    test('soma o tempo em curso e para a partida', () {
      final played = place(
        almostSolved().copyWith(elapsed: const Duration(minutes: 3)),
        2,
        4,
      );
      final done = CompleteGame(FakeGameRepository(), FakeStatsRepository())(
        played,
        const Duration(seconds: 20),
      )!.session;
      expect(done.elapsed, const Duration(minutes: 3, seconds: 20));
      expect(done.isPaused, isTrue);
      expect(done.board, played.board);
    });

    test('tabuleiro incompleto ou com erro não conclui nada', () {
      final repo = FakeGameRepository()..stored = newSession();
      final wrong = place(almostSolved(), 2, 1);
      expect(
        CompleteGame(repo, FakeStatsRepository())(newSession(), Duration.zero),
        isNull,
      );
      expect(
        CompleteGame(repo, FakeStatsRepository())(wrong, Duration.zero),
        isNull,
      );
      expect(repo.clears, 0);
      expect(repo.stored, isNotNull);
    });

    test('conta a partida antes de apagar o salvamento', () async {
      final gate = Completer<void>();
      final repo = FakeGameRepository()..stored = almostSolved();
      final stats = FakeStatsRepository()..gate = gate.future;
      final done = CompleteGame(repo, stats)(
        place(almostSolved(), 2, 4),
        const Duration(minutes: 5),
      )!;
      await pumpEventQueue();
      expect(repo.stored, isNotNull, reason: 'ainda não foi contada');
      gate.complete();
      await done.cleared;
      expect(repo.stored, isNull);
      expect(stats.stored[Difficulty.easy].best, const Duration(minutes: 5));
    });

    test('falha nas estatísticas não segura a partida concluída', () async {
      final repo = FakeGameRepository()..stored = almostSolved();
      final done = CompleteGame(repo, FakeStatsRepository()..fail = true)(
        place(almostSolved(), 2, 4),
        Duration.zero,
      )!;
      expect((await done.cleared).isOk, isTrue);
      expect(repo.stored, isNull);
    });
  });

  group('OpenStats', () {
    test('devolve o que está salvo, sem gravar', () async {
      final repo = FakeStatsRepository();
      final before = repo.stored;
      expect((await OpenStats(repo)()).valueOrNull, before);
      expect(identical(repo.stored, before), isTrue);
    });

    test('o aviso de recomeço aparece uma vez só', () async {
      final repo = FakeStatsRepository()..stored = GameStats(restarted: true);
      expect((await OpenStats(repo)()).valueOrNull!.restarted, isTrue);
      expect((await OpenStats(repo)()).valueOrNull!.restarted, isFalse);
    });

    test('falha de leitura vira Err', () async {
      expect(
        (await OpenStats(FakeStatsRepository()..fail = true)()).isOk,
        isFalse,
      );
    });
  });

  test('LoadSettings e UpdateSettings', () async {
    final repo = FakeSettingsRepository();
    expect(await LoadSettings(repo)(), Settings.defaults);
    const changed = Settings(theme: AppTheme.dark, showTimer: false);
    await UpdateSettings(repo)(changed);
    expect(await LoadSettings(repo)(), changed);
  });
}
