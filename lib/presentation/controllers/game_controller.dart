import 'dart:async';
import 'dart:developer' as developer;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sudoku/app/providers.dart';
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

/// Estado da tela de jogo: a partida e o que é só da interface.
@immutable
class GameState {
  const new({
    required this.session,
    this.selected,
    this.pencil = false,
    this.highlightNumber,
  });

  final GameSession session;

  /// Célula selecionada (0 a 80).
  final int? selected;

  /// Modo rascunho (lápis) ligado.
  final bool pencil;

  /// Número cujas ocorrências ficam destacadas (RF07a).
  final int? highlightNumber;

  GameState copyWith({
    GameSession? session,
    int? Function()? selected,
    bool? pencil,
    int? Function()? highlightNumber,
  }) => GameState(
    session: session ?? this.session,
    selected: selected != null ? selected() : this.selected,
    pencil: pencil ?? this.pencil,
    highlightNumber: highlightNumber != null
        ? highlightNumber()
        : this.highlightNumber,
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

  @override
  GameState? build() {
    _lifecycle = AppLifecycleListener(onHide: _onHide);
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

  /// Tempo total de jogo: o acumulado mais o trecho em curso.
  Duration get elapsed => (_session?.elapsed ?? Duration.zero) + _running;

  Duration get _running =>
      _stopwatch.isRunning ? _stopwatch.elapsed : Duration.zero;

  /// Gera e começa uma partida nova. `false` se a geração falhar.
  Future<bool> startNew(Difficulty difficulty) async {
    _stopClock();
    final result = await StartNewGame(
      ref.read(puzzleGeneratorProvider),
      ref.read(gameRepositoryProvider),
    )(difficulty);
    switch (result) {
      case Ok(:final value):
        state = GameState(session: value);
        _startClock();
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
  }

  /// Retoma a partida salva ou pausada.
  void resume() {
    final s = _session;
    if (s == null || s.isCompleted) return;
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

  void selectCell(int index) {
    final st = state;
    if (st == null || st.session.isPaused) return;
    final value = st.session.board[index].value;
    state = st.copyWith(
      selected: () => index,
      highlightNumber: () => value == 0 ? null : value,
    );
  }

  /// Tecla numérica: insere (caneta) ou anota (lápis) na célula selecionada.
  /// Sem seleção, só destaca o número.
  void inputNumber(int n) {
    final st = state;
    if (st == null || st.session.isPaused) return;
    final settings = ref.read(settingsControllerProvider);
    final feedback = ref.read(feedbackServiceProvider)..tap(settings);
    final index = st.selected;
    state = st.copyWith(highlightNumber: () => n);
    if (index == null) return;
    final before = st.session;
    final after = st.pencil
        ? const ToggleNote()(before, index, n)
        : const PlaceNumber()(before, index, n);
    if (after.mistakes > before.mistakes) feedback.mistake(settings);
    _set(after);
  }

  void erase() {
    final st = state;
    final index = st?.selected;
    if (st == null || index == null) return;
    ref.read(feedbackServiceProvider).tap(ref.read(settingsControllerProvider));
    _set(const EraseEntry()(st.session, index));
  }

  void undo() => _apply(const UndoMove().call);

  void redo() => _apply(const RedoMove().call);

  void togglePencil() {
    final st = state;
    if (st == null || st.session.isPaused) return;
    state = st.copyWith(pencil: !st.pencil);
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
    _set(result.session);
  }

  void _apply(GameSession Function(GameSession) useCase) {
    final s = _session;
    if (s == null) return;
    _set(useCase(s));
  }

  void _set(GameSession next, {bool save = true}) {
    final st = state;
    if (st == null || identical(next, st.session)) return;
    if (next.isCompleted && !st.session.isCompleted) {
      _complete(st, next);
      return;
    }
    state = st.copyWith(session: next);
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
    unawaited(CompleteGame(ref.read(gameRepositoryProvider))(done));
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
    if (result case Err(:final error)) {
      // Registrado; a próxima ação tenta de novo.
      developer.log('salvamento falhou', name: 'sudoku.game', error: error);
    }
  }

  /// O app saiu da tela: pausa e salva (PRD, fluxo "Pausar").
  void _onHide() => pause();
}
