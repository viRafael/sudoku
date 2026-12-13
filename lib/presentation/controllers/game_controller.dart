import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/usecases/complete_game.dart';
import 'package:sudoku/domain/usecases/erase_entry.dart';
import 'package:sudoku/domain/usecases/pause_game.dart';
import 'package:sudoku/domain/usecases/place_number.dart';
import 'package:sudoku/domain/usecases/redo_move.dart';
import 'package:sudoku/domain/usecases/request_hint.dart';
import 'package:sudoku/domain/usecases/resume_game.dart';
import 'package:sudoku/domain/usecases/save_game.dart';
import 'package:sudoku/domain/usecases/start_new_game.dart';
import 'package:sudoku/domain/usecases/toggle_note.dart';
import 'package:sudoku/domain/usecases/undo_move.dart';
import 'package:sudoku/presentation/controllers/settings_controller.dart';
import 'package:sudoku/presentation/di.dart';

/// O que acabou de acontecer na partida. A interface usa para anunciar ao
/// leitor de tela, mostrar avisos e destacar a célula afetada.
enum GameEventKind {
  placed,
  mistake,
  noted,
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

  /// Célula afetada.
  final int cell;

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

/// Estado da tela de jogo: a partida e o que é só da interface.
@immutable
class GameState {
  const new({
    required this.session,
    this.selected,
    this.pencil = false,
    this.highlightNumber,
    this.event,
  });

  final GameSession session;

  /// Célula selecionada (0 a 80).
  final int? selected;

  /// Modo rascunho (lápis) ligado.
  final bool pencil;

  /// Número cujas ocorrências ficam destacadas (RF07a).
  final int? highlightNumber;

  /// Último evento da partida.
  final GameEvent? event;

  GameState copyWith({
    GameSession? session,
    int? Function()? selected,
    bool? pencil,
    int? Function()? highlightNumber,
    GameEvent? event,
    bool clearEvent = false,
  }) => GameState(
    session: session ?? this.session,
    selected: selected != null ? selected() : this.selected,
    pencil: pencil ?? this.pencil,
    highlightNumber: highlightNumber != null
        ? highlightNumber()
        : this.highlightNumber,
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

  final Stopwatch _stopwatch = Stopwatch();
  Timer? _saveTimer;
  AppLifecycleListener? _lifecycle;
  bool _starting = false;
  bool _saveFailed = false;
  int _hideCount = 0;
  int _serial = 0;

  @override
  GameState? build() {
    _lifecycle = AppLifecycleListener(onHide: _onHide, onShow: _onShow);
    ref.onDispose(() {
      _saveTimer?.cancel();
      _lifecycle?.dispose();
      _stopwatch.stop();
    });
    final saved = ref.read(initialGameProvider);
    if (saved == null || saved.isCompleted) return null;
    // Uma partida salva sempre volta pausada; "Continuar" a retoma.
    return GameState(session: const PauseGame()(saved, Duration.zero));
  }

  GameSession? get _session => state?.session;

  /// Há uma partida que pode ser continuada.
  bool get hasActiveGame {
    final s = _session;
    return s != null && !s.isCompleted;
  }

  /// O cronômetro está correndo.
  bool get isRunning => _stopwatch.isRunning;

  /// Quantas vezes o app saiu da tela. Quem pausa por conta própria (as
  /// configurações abertas pelo jogo) compara antes e depois para não retomar
  /// uma partida que o sistema pausou no meio-tempo (QA-08).
  int get hideCount => _hideCount;

  /// Tempo total de jogo: o acumulado mais o trecho em curso.
  Duration get elapsed => (_session?.elapsed ?? Duration.zero) + _running;

  Duration get _running =>
      _stopwatch.isRunning ? _stopwatch.elapsed : Duration.zero;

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
      final result = await StartNewGame(
        ref.read(puzzleGeneratorProvider),
        ref.read(gameRepositoryProvider),
      )(difficulty);
      if (!ref.mounted) return false;
      switch (result) {
        case Ok(:final value):
          _stopClock();
          _saveTimer?.cancel();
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

  /// Pausa e salva na hora.
  void pause() {
    final s = _session;
    if (s == null || s.isPaused || s.isCompleted) return;
    final running = _stopClock();
    _set(const PauseGame()(s, running), save: false);
    unawaited(_saveNow());
  }

  /// Seleciona a célula. Uma célula com número passa a destacar esse número;
  /// uma vazia mantém o destaque atual, para conferir onde ele cabe (JE-05).
  void selectCell(int index) {
    final st = state;
    if (st == null || st.session.isPaused) return;
    final value = st.session.board[index].value;
    state = st.copyWith(
      selected: () => index,
      highlightNumber: () => value == 0 ? st.highlightNumber : value,
      clearEvent: true,
    );
  }

  /// Tecla numérica: insere (caneta) ou anota (lápis) na célula selecionada.
  /// Sem seleção, só destaca o número.
  void inputNumber(int n) {
    final st = state;
    if (st == null || st.session.isPaused) return;
    final settings = ref.read(settingsControllerProvider);
    final feedback = ref.read(feedbackServiceProvider);
    final index = st.selected;
    state = st.copyWith(highlightNumber: () => n);
    if (index == null) {
      feedback.tap(settings);
      return;
    }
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
    final settings = ref.read(settingsControllerProvider);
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
    // O número apagado deixa de ser destacado (QA-14).
    state = st.copyWith(highlightNumber: () => null);
    _set(next, event: _event(GameEventKind.erased, index));
  }

  void undo() => _history(const UndoMove().call, GameEventKind.undone);

  void redo() => _history(const RedoMove().call, GameEventKind.redone);

  void togglePencil() {
    final st = state;
    if (st == null || st.session.isPaused) return;
    state = st.copyWith(pencil: !st.pencil, clearEvent: true);
  }

  void hint() {
    final st = state;
    if (st == null) return;
    final result = const RequestHint()(st.session, selected: st.selected);
    final index = result.index;
    if (index == null) return;
    ref.read(feedbackServiceProvider).tap(ref.read(settingsControllerProvider));
    state = st.copyWith(
      selected: () => index,
      highlightNumber: () => result.session.board[index].value,
    );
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
    for (var i = 0; i < 81; i++) {
      final a = st.session.board[i];
      final b = next.board[i];
      if (a == b) continue;
      if (a.value != b.value) {
        changed = i;
        break;
      }
      notesOnly ??= i;
    }
    changed ??= notesOnly;
    if (changed != null) {
      final value = next.board[changed].value;
      state = st.copyWith(
        selected: () => changed,
        highlightNumber: () => value == 0 ? null : value,
      );
    }
    _set(next, event: changed == null ? null : _event(k, changed));
  }

  GameEvent _event(GameEventKind kind, int cell) =>
      GameEvent(kind, cell, ++_serial);

  void _set(GameSession next, {bool save = true, GameEvent? event}) {
    final st = state;
    if (st == null || identical(next, st.session)) return;
    if (next.isCompleted && !st.session.isCompleted) {
      _complete(st, next);
      return;
    }
    state = st.copyWith(session: next, event: event);
    if (save) _scheduleSave();
  }

  void _complete(GameState st, GameSession next) {
    final running = _stopClock();
    final done = next.copyWith(elapsed: next.elapsed + running, isPaused: true);
    _saveTimer?.cancel();
    state = st.copyWith(
      session: done,
      selected: () => null,
      highlightNumber: () => null,
      pencil: false,
    );
    ref
        .read(feedbackServiceProvider)
        .completed(ref.read(settingsControllerProvider));
    // O repositório põe a remoção na fila depois de qualquer gravação em
    // andamento, então "Continuar" não volta (AR-02).
    unawaited(
      CompleteGame(ref.read(gameRepositoryProvider))(done).then((result) {
        if (result case Err(:final error)) {
          developer.log('remoção falhou', name: 'sudoku.game', error: error);
        }
      }),
    );
  }

  void _startClock() {
    _stopwatch
      ..reset()
      ..start();
  }

  /// Para o cronômetro e devolve o trecho que estava correndo.
  Duration _stopClock() {
    final running = _stopwatch.isRunning ? _stopwatch.elapsed : Duration.zero;
    _stopwatch
      ..stop()
      ..reset();
    return running;
  }

  void _scheduleSave() {
    _saveTimer?.cancel();
    _saveTimer = Timer(saveDelay, () => unawaited(_saveNow()));
  }

  /// Salva já, com o tempo em curso somado, sem alterar o estado.
  Future<void> _saveNow() async {
    _saveTimer?.cancel();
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
