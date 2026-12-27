import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/board.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/hint.dart';
import 'package:sudoku/domain/usecases/complete_game.dart';
import 'package:sudoku/domain/usecases/erase_entry.dart';
import 'package:sudoku/domain/usecases/fill_notes.dart';
import 'package:sudoku/domain/usecases/find_hint.dart';
import 'package:sudoku/domain/usecases/pause_game.dart';
import 'package:sudoku/domain/usecases/place_number.dart';
import 'package:sudoku/domain/usecases/redo_move.dart';
import 'package:sudoku/domain/usecases/request_hint.dart';
import 'package:sudoku/domain/usecases/resume_game.dart';
import 'package:sudoku/domain/usecases/save_game.dart';
import 'package:sudoku/domain/usecases/start_new_game.dart';
import 'package:sudoku/domain/usecases/toggle_note.dart';
import 'package:sudoku/domain/usecases/undo_move.dart';
import 'package:sudoku/presentation/controllers/duel_controller.dart';
import 'package:sudoku/presentation/controllers/game_place.dart';
import 'package:sudoku/presentation/di.dart';

/// O que acabou de acontecer na partida. A interface usa para anunciar ao
/// leitor de tela, mostrar avisos e destacar a célula afetada.
enum GameEventKind {
  placed,
  mistake,
  noted,
  notesFilled,
  erased,
  hint,

  undone,
  redone,

  /// Toque ignorado: a célula é uma pista.
  rejectedGiven,

  /// Toque ignorado: lápis numa célula que já tem número.
  rejectedFilled,
}

@immutable
class GameEvent {
  const new(this.kind, this.cell, this.serial);

  final GameEventKind kind;

  /// Célula afetada, ou `null` se a ação valeu para o tabuleiro inteiro.
  final int? cell;

  /// Muda a cada evento, para dois eventos iguais seguidos serem distintos.
  final int serial;

  bool get isRejection =>
      kind == GameEventKind.rejectedGiven ||
      kind == GameEventKind.rejectedFilled;

  @override
  bool operator ==(Object other) =>
      other is GameEvent && other.serial == serial;

  @override
  int get hashCode => serial;
}

/// A dica explicada na tela, e até onde ela já foi aberta.
@immutable
class OpenHint {
  const new(this.hint, [this.step]);

  final Hint hint;

  /// Passo cuja explicação está aberta. `null` na primeira camada, que só diz
  /// onde olhar (ou, com um número errado, só que ele existe).
  final int? step;

  /// Há outro passo depois do que está aberto.
  bool get hasNext => switch (hint) {
    LogicHint(:final steps) => step == null || step! < steps.length - 1,
    MistakeHint() => step == null,
  };
}

/// Estado da tela de jogo: a partida e o que é só da interface.
@immutable
class GameState {
  const new({
    required this.session,
    this.selected,
    this.pencil = false,
    this.keypadNumber,
    this.pinnedNumber,
    this.hint,
    this.event,
  });

  final GameSession session;

  /// Célula selecionada (0 a 80).
  final int? selected;

  /// Modo rascunho (lápis) ligado.
  final bool pencil;

  /// Última tecla numérica tocada sem nenhuma célula selecionada.
  final int? keypadNumber;

  /// Número preso no modo "número primeiro".
  final int? pinnedNumber;

  /// Número cujas ocorrências ficam destacadas (RF07a): o preso, o da célula
  /// selecionada ou, sem seleção, o da tecla tocada. Uma célula vazia não
  /// destaca número nenhum.
  int? get highlightNumber {
    if (pinnedNumber != null) return pinnedNumber;
    final index = selected;
    if (index == null) return keypadNumber;
    final value = session.board[index].value;
    return value == 0 ? null : value;
  }

  /// Dica explicada que está aberta. Some quando o tabuleiro muda.
  final OpenHint? hint;

  /// Último evento da partida.
  final GameEvent? event;

  GameState copyWith({
    GameSession? session,
    int? Function()? selected,
    bool? pencil,
    int? Function()? keypadNumber,
    int? Function()? pinnedNumber,
    OpenHint? Function()? hint,
    GameEvent? event,
    bool clearEvent = false,
  }) => GameState(
    session: session ?? this.session,
    selected: selected != null ? selected() : this.selected,
    pencil: pencil ?? this.pencil,
    keypadNumber: keypadNumber != null ? keypadNumber() : this.keypadNumber,
    pinnedNumber: pinnedNumber != null ? pinnedNumber() : this.pinnedNumber,
    hint: hint != null ? hint() : this.hint,
    event: clearEvent ? null : event ?? this.event,
  );
}

final gameControllerProvider = NotifierProvider<GameController, GameState?>(
  GameController.new,
);

/// Orquestra a partida: chama os casos de uso, mede o tempo, salva e reage
/// ao app ir para segundo plano. `null` quando não há partida.
class GameController extends Notifier<GameState?> {
  /// Intervalo para agrupar ações seguidas num só salvamento.
  static const saveDelay = Duration(milliseconds: 400);

  /// Leitura do relógio quando o trecho em curso começou; `null` parado.
  Duration? _runningSince;
  Timer? _saveTimer;
  AppLifecycleListener? _lifecycle;
  bool _starting = false;
  bool _saveFailed = false;

  /// Partida com jogadas que esperam o [saveDelay] para serem gravadas.
  GameSession? _unsaved;

  /// Registro e remoção da última partida concluída, enquanto não terminam.
  Future<void>? _finishing;
  int _hideCount = 0;
  int _serial = 0;

  @override
  GameState? build() {
    _lifecycle = AppLifecycleListener(onHide: _onHide, onShow: _onShow);
    // Lidos aqui: o `ref` não pode ser usado dentro do onDispose.
    final games = ref.read(gameRepositoryProvider);
    final clock = ref.read(clockProvider);
    ref.onDispose(() {
      _saveTimer?.cancel();
      _lifecycle?.dispose();
      // Sair da tela de uma partida separada descarta o controlador: a jogada
      // que ainda esperava é gravada agora.
      if (_unsaved case final s?) {
        final since = _runningSince;
        final running = since == null ? Duration.zero : clock.now() - since;
        unawaited(SaveGame(games)(s.copyWith(elapsed: s.elapsed + running)));
      }
      _unsaved = null;
      _runningSince = null;
    });
    // Sair do modo "número primeiro" solta o número preso.
    ref.listen(gameSettingsProvider.select((s) => s.numberFirst), (
      _,
      numberFirst,
    ) {
      final st = state;
      if (st != null && !numberFirst) {
        state = st.copyWith(pinnedNumber: () => null);
      }
    });
    final saved = ref.read(initialGameProvider);
    if (saved == null || saved.isCompleted) return null;
    final place = ref.read(gamePlaceProvider);
    if (!place.rules.canPause) {
      // O relógio desta partida já dá o tempo decorrido: nada a somar.
      _runningSince = Duration.zero;
      return GameState(
        session: saved.copyWith(elapsed: Duration.zero, isPaused: false),
      );
    }
    // Uma partida salva sempre volta pausada. "Continuar" a retoma; as que têm
    // tela própria já abrem correndo, se o app estiver à vista.
    final paused = const PauseGame()(saved, Duration.zero);
    if (!place.startsRunning || !_appVisible) {
      return GameState(session: paused);
    }
    _runningSince = clock.now();
    return GameState(session: const ResumeGame()(paused));
  }

  GameSession? get _session => state?.session;

  /// Termina quando a conclusão da partida estiver gravada.
  Future<void> get finished => _finishing ?? Future.value();

  int get mistakes => _session?.mistakes ?? 0;

  /// Há uma partida que pode ser continuada.
  bool get hasActiveGame {
    final s = _session;
    return s != null && !s.isCompleted;
  }

  /// O cronômetro está correndo.
  bool get isRunning => _runningSince != null;

  /// Quantas vezes o app saiu da tela. Quem pausa por conta própria (as
  /// configurações abertas pelo jogo) compara antes e depois para não retomar
  /// uma partida que o sistema pausou no meio-tempo (QA-08).
  int get hideCount => _hideCount;

  /// Tempo total de jogo: o acumulado mais o trecho em curso.
  Duration get elapsed => (_session?.elapsed ?? Duration.zero) + _running;

  Duration get _running {
    final since = _runningSince;
    return since == null
        ? Duration.zero
        : ref.read(clockProvider).now() - since;
  }

  static bool get _appVisible {
    final s = WidgetsBinding.instance.lifecycleState;
    return s == null || s == AppLifecycleState.resumed;
  }

  /// Gera e começa uma partida nova. `false` se a geração falhar ou se já
  /// houver uma geração em andamento (toque duplo, QA-10).
  Future<bool> startNew(Difficulty difficulty) async {
    if (_starting) return false;
    _starting = true;
    try {
      // A remoção da partida concluída não pode apagar a que vai ser criada.
      await _finishing;
      if (!ref.mounted) return false;
      final result = await StartNewGame(
        ref.read(puzzleGeneratorProvider),
        ref.read(gameRepositoryProvider),
      )(difficulty);
      if (!ref.mounted) return false;
      switch (result) {
        case Ok(:final value):
          _stopClock();
          _saveTimer?.cancel();
          _unsaved = null;
          if (_appVisible) {
            state = GameState(session: value);
            _startClock();
          } else {
            // O app saiu da tela durante a geração: a partida nasce pausada,
            // sem contar o tempo em segundo plano (AR-08, QA-07).
            state = GameState(session: value.copyWith(isPaused: true));
            unawaited(_saveNow());
          }
          return true;
        case Err(:final error, :final stackTrace):
          developer.log(
            'geração falhou',
            name: 'sudoku.game',
            error: error,
            stackTrace: stackTrace,
          );
          return false;
      }
    } finally {
      _starting = false;
    }
  }

  /// Retoma a partida pausada. Não faz nada se ela já estiver correndo
  /// (AR-09).
  void resume() {
    final s = _session;
    if (s == null || !s.isPaused || s.isCompleted) return;
    _set(const ResumeGame()(s), save: false);
    _startClock();
  }

  /// Pausa e salva na hora. Numa partida sem pausa, só salva.
  void pause() {
    final s = _session;
    if (s == null || s.isPaused || s.isCompleted) return;
    if (!ref.read(gamePlaceProvider).rules.canPause) {
      unawaited(_saveNow());
      return;
    }
    final running = _stopClock();
    _set(const PauseGame()(s, running), save: false);
    unawaited(_saveNow());
  }

  /// Seleciona a célula. O destaque passa a ser o do número dela, se houver.
  /// Com um número preso, uma célula vazia também o recebe (caneta ou lápis).
  /// Com a dica aberta, o tabuleiro não responde: ela explica outra célula.
  void selectCell(int index) {
    final st = state;
    if (st == null || st.session.isPaused || st.hint != null) return;
    state = st.copyWith(selected: () => index, clearEvent: true);
    final pinned = st.pinnedNumber;
    if (pinned != null && st.session.board[index].isEmpty) {
      _enter(index, pinned);
    }
  }

  /// Tecla numérica: insere (caneta) ou anota (lápis) na célula selecionada.
  /// Sem seleção, só destaca o número. No modo "número primeiro", prende o
  /// número, ou o solta se ele já estava preso.
  void inputNumber(int n) {
    final st = state;
    if (st == null || st.session.isPaused) return;
    final settings = ref.read(gameSettingsProvider);
    final feedback = ref.read(feedbackServiceProvider);
    if (settings.numberFirst) {
      state = st.copyWith(
        pinnedNumber: () => st.pinnedNumber == n ? null : n,
        clearEvent: true,
      );
      feedback.tap(settings);
      return;
    }
    final index = st.selected;
    if (index == null) {
      state = st.copyWith(keypadNumber: () => n);
      feedback.tap(settings);
      return;
    }
    _enter(index, n);
  }

  /// Insere ou anota [n] na célula [index].
  void _enter(int index, int n) {
    final st = state!;
    final settings = ref.read(gameSettingsProvider);
    final feedback = ref.read(feedbackServiceProvider);
    final before = st.session;
    final after = st.pencil
        ? const ToggleNote()(before, index, n)
        : const PlaceNumber()(before, index, n);
    if (identical(after, before)) {
      final cell = before.board[index];
      final reason = cell.isGiven
          ? GameEventKind.rejectedGiven
          : (st.pencil && !cell.isEmpty)
          ? GameEventKind.rejectedFilled
          : null;
      // Nada mudou: sem a vibração de "aceito" (NU-04).
      if (reason != null) {
        feedback.rejected(settings);
        state = state!.copyWith(event: _event(reason, index));
      }
      return;
    }
    final isMistake = after.mistakes > before.mistakes;
    // Com o destaque de erros desligado, o erro não se denuncia pela
    // vibração nem pelo som (JE-08).
    if (isMistake && settings.highlightErrors) {
      feedback.mistake(settings);
    } else {
      feedback.tap(settings);
    }
    _set(
      after,
      event: _event(
        st.pencil
            ? GameEventKind.noted
            : isMistake
            ? GameEventKind.mistake
            : GameEventKind.placed,
        index,
      ),
    );
  }

  void erase() {
    final st = state;
    final index = st?.selected;
    if (st == null || index == null || st.session.isPaused) return;
    final settings = ref.read(gameSettingsProvider);
    final feedback = ref.read(feedbackServiceProvider);
    final next = const EraseEntry()(st.session, index);
    if (identical(next, st.session)) {
      if (st.session.board[index].isGiven) {
        feedback.rejected(settings);
        state = st.copyWith(event: _event(GameEventKind.rejectedGiven, index));
      }
      return;
    }
    feedback.tap(settings);
    _set(next, event: _event(GameEventKind.erased, index));
  }

  void undo() => _history(const UndoMove().call, GameEventKind.undone);

  void redo() => _history(const RedoMove().call, GameEventKind.redone);

  void togglePencil() {
    final st = state;
    if (st == null || st.session.isPaused) return;
    state = st.copyWith(pencil: !st.pencil, clearEvent: true);
  }

  /// Preenche as anotações de todas as células vazias, num passo só.
  void fillNotes() {
    final st = state;
    if (st == null) return;
    final next = const FillNotes()(st.session);
    if (identical(next, st.session)) return;
    ref.read(feedbackServiceProvider).tap(ref.read(gameSettingsProvider));
    _set(next, event: _event(GameEventKind.notesFilled, null));
  }

  /// Abre a explicação do próximo passo ou, com ela desligada nas
  /// configurações, coloca o número direto. Abrir não conta como dica usada.
  ///
  /// Com o destaque de erros desligado, um número errado nunca é corrigido sem
  /// perguntar, nem pela dica direta.
  void hint() {
    final st = state;
    if (st == null || st.hint != null) return;
    if (!ref.read(gamePlaceProvider).rules.canHint) return;
    final settings = ref.read(gameSettingsProvider);
    if (settings.explainHints ||
        (!settings.highlightErrors && _hasMistake(st.session))) {
      final found = FindHint(ref.read(techniqueFinderProvider))(st.session);
      if (found != null) {
        ref.read(feedbackServiceProvider).tap(settings);
        state = st.copyWith(hint: () => OpenHint(found), clearEvent: true);
        return;
      }
    }
    _reveal(st.selected);
  }

  static bool _hasMistake(GameSession s) =>
      Iterable<int>.generate(Board.cellCount).any(s.isMistakeAt);

  /// Abre a explicação ou passa ao próximo passo dela. É aqui que a dica
  /// conta, uma vez só.
  void nextHintStep() {
    final st = state;
    final open = st?.hint;
    if (st == null || open == null || !open.hasNext) return;
    ref.read(feedbackServiceProvider).tap(ref.read(gameSettingsProvider));
    final step = open.step == null ? 0 : open.step! + 1;
    state = st.copyWith(hint: () => OpenHint(open.hint, step));
    _set(st.session.countHint(open.hint.cell));
  }

  /// Coloca o número da dica aberta.
  void showHintNumber() {
    final open = state?.hint;
    if (open != null) _reveal(open.hint.cell);
  }

  /// Fecha a explicação sem mexer no tabuleiro. Se ela mostrou um número
  /// errado, ele fica selecionado, para ser corrigido.
  void closeHint() {
    final st = state;
    final open = st?.hint;
    if (st == null || open == null) return;
    final located =
        open.step != null || ref.read(gameSettingsProvider).highlightErrors;
    state = st.copyWith(
      hint: () => null,
      selected: open.hint is MistakeHint && located
          ? () => open.hint.cell
          : null,
    );
  }

  void _reveal(int? cell) {
    final st = state!;
    final result = const RequestHint()(st.session, selected: cell);
    final index = result.index;
    if (index == null) return;
    ref.read(feedbackServiceProvider).tap(ref.read(gameSettingsProvider));
    state = st.copyWith(selected: () => index);
    _set(result.session, event: _event(GameEventKind.hint, index));
  }

  /// Desfazer e refazer selecionam a célula que mudou (JE-12) e destacam o
  /// número dela.
  void _history(GameSession Function(GameSession) useCase, GameEventKind k) {
    final st = state;
    if (st == null) return;
    final next = useCase(st.session);
    if (identical(next, st.session)) return;
    // A célula cujo número mudou; os rascunhos limpos nos vizinhos (D82)
    // mudam no mesmo passo, mas não são a jogada.
    int? changed;
    int? notesOnly;
    var notesChanged = 0;
    for (var i = 0; i < 81; i++) {
      final a = st.session.board[i];
      final b = next.board[i];
      if (a == b) continue;
      if (a.value != b.value) {
        changed = i;
        break;
      }
      notesOnly ??= i;
      notesChanged++;
    }
    // Só anotações em várias células: foi o preenchimento em lote, que não
    // tem uma célula para selecionar.
    if (notesChanged == 1) changed ??= notesOnly;
    if (changed != null) {
      state = st.copyWith(selected: () => changed);
    }
    _set(next, event: _event(k, changed));
  }

  GameEvent _event(GameEventKind kind, int? cell) =>
      GameEvent(kind, cell, ++_serial);

  void _set(GameSession next, {bool save = true, GameEvent? event}) {
    final st = state;
    if (st == null || identical(next, st.session)) return;
    if (!st.session.isCompleted) {
      final daily = ref.read(dailyRepositoryProvider);
      final place = ref.read(gamePlaceProvider);
      final done = CompleteGame(
        ref.read(gameRepositoryProvider),
        switch (place) {
          GamePlace(duelId: _?) => null,
          GamePlace(:final mode?) =>
            ref.read(modeRepositoryProvider).statsOf(mode),
          _ => ref.read(statsRepositoryProvider),
        },
        mark: switch (place) {
          GamePlace(:final puzzle?) => (counted) => daily.complete(
            puzzle,
            after: counted,
          ),
          GamePlace(:final duelId?) =>
            (_) => ref
                .read(duelControllerProvider.notifier)
                .finish(duelId, mistakes: next.mistakes),
          _ => null,
        },
      )(next, _running);
      if (done != null) {
        _onCompleted(st, done);
        return;
      }
    }
    final pinned = st.pinnedNumber;
    final done =
        pinned != null &&
        next.remaining(
              pinned,
              countMistakes: !ref.read(gameSettingsProvider).highlightErrors,
            ) ==
            0;
    state = st.copyWith(
      session: next,
      event: event,
      hint: next.board == st.session.board ? null : () => null,
      // Os nove já estão no tabuleiro: não há mais onde colocar.
      pinnedNumber: done ? () => null : null,
    );
    if (save) _scheduleSave();
  }

  /// Partida encerrada pelo caso de uso: aqui fica só o que é de interface.
  void _onCompleted(GameState st, CompletedGame done) {
    _stopClock();
    _saveTimer?.cancel();
    _unsaved = null;
    // Antes do estado: a tela pode esperar por [finished] assim que souber.
    _finishing = done.cleared.then((result) {
      if (result case Err(:final error)) {
        developer.log('remoção falhou', name: 'sudoku.game', error: error);
      }
    });
    state = st.copyWith(
      session: done.session,
      selected: () => null,
      keypadNumber: () => null,
      pinnedNumber: () => null,
      hint: () => null,
      pencil: false,
    );
    ref.read(feedbackServiceProvider).completed(ref.read(gameSettingsProvider));
  }

  void _startClock() => _runningSince = ref.read(clockProvider).now();

  /// Para o cronômetro e devolve o trecho que estava correndo.
  Duration _stopClock() {
    final running = _running;
    _runningSince = null;
    return running;
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _unsaved = _session;
    _saveTimer = Timer(saveDelay, () => unawaited(_saveNow()));
  }

  /// Salva já, com o tempo em curso somado, sem alterar o estado.
  Future<void> _saveNow() async {
    _saveTimer?.cancel();
    _unsaved = null;
    final s = _session;
    if (s == null || s.isCompleted) return;
    final snapshot = s.copyWith(elapsed: elapsed);
    final result = await SaveGame(ref.read(gameRepositoryProvider))(snapshot);
    _saveFailed = result is Err;
    if (result case Err(:final error)) {
      // Registrado; tenta de novo na próxima ação ou quando o app voltar.
      developer.log('salvamento falhou', name: 'sudoku.game', error: error);
    }
  }

  /// O app saiu da tela: pausa e salva (PRD, fluxo "Pausar").
  void _onHide() {
    _hideCount++;
    pause();
  }

  /// O app voltou: repete um salvamento que tinha falhado (AR-13).
  void _onShow() {
    if (_saveFailed) unawaited(_saveNow());
  }
}
