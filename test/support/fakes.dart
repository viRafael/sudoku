import 'dart:async';

import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/daily_progress.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/entities/duel.dart';
import 'package:sudoku/domain/entities/game_mode.dart';
import 'package:sudoku/domain/entities/game_session.dart';
import 'package:sudoku/domain/entities/game_stats.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/domain/repositories/daily_repository.dart';
import 'package:sudoku/domain/repositories/duel_repository.dart';
import 'package:sudoku/domain/repositories/game_repository.dart';
import 'package:sudoku/domain/repositories/mode_repository.dart';
import 'package:sudoku/domain/repositories/settings_repository.dart';
import 'package:sudoku/domain/repositories/stats_repository.dart';
import 'package:sudoku/domain/services/boot_clock.dart';
import 'package:sudoku/domain/services/clock.dart';
import 'package:sudoku/domain/services/daily_puzzle_source.dart';
import 'package:sudoku/domain/services/puzzle_generator.dart';
import 'package:sudoku/domain/services/qr_scanner.dart';
import 'package:sudoku/domain/services/text_sharer.dart';
import 'package:sudoku/domain/services/today.dart';

List<int> parseGrid(String s) => [
  for (final ch in s.replaceAll(RegExp(r'\s'), '').split(''))
    if (ch == '.') 0 else int.parse(ch),
];

/// Puzzle clássico de solução única.
final List<int> puzzleGivens = parseGrid('''
53..7....
6..195...
.98....6.
8...6...3
4..8.3..1
7...2...6
.6....28.
...419..5
....8..79
''');

final List<int> puzzleSolution = parseGrid('''
534678912
672195348
198342567
859761423
426853791
713924856
961537284
287419635
345286179
''');

GameSession newSession({Difficulty difficulty = Difficulty.medium}) =>
    GameSession.start(
      difficulty: difficulty,
      givens: puzzleGivens,
      solution: puzzleSolution,
    );

/// Sessão a uma célula do fim: só a célula 2 (valor 4) está vazia.
GameSession almostSolved() {
  final givens = List<int>.of(puzzleSolution)..[2] = 0;
  return GameSession.start(
    difficulty: Difficulty.easy,
    givens: givens,
    solution: puzzleSolution,
  );
}

/// Relógio que só anda quando o teste manda.
class FakeClock implements Clock {
  Duration _now = const Duration(hours: 5);

  void advance(Duration d) => _now += d;

  @override
  Duration now() => _now;
}

class FakePuzzleGenerator implements PuzzleGenerator {
  new({this.fail = false});

  bool fail;
  final List<Difficulty> requested = [];

  @override
  Future<GeneratedPuzzle> generate(Difficulty difficulty) async {
    requested.add(difficulty);
    if (fail) throw StateError('falha simulada');
    return GeneratedPuzzle(givens: puzzleGivens, solution: puzzleSolution);
  }
}

class FakeGameRepository implements GameRepository {
  GameSession? stored;
  bool failLoad = false;
  bool failSave = false;
  int saves = 0;
  int clears = 0;

  @override
  Future<Result<GameSession?>> load() async =>
      failLoad ? Err(StateError('leitura')) : Ok(stored);

  @override
  Future<Result<void>> save(GameSession session) async {
    saves++;
    if (failSave) return Err(StateError('gravação'));
    stored = session;
    return const Ok(null);
  }

  @override
  Future<Result<void>> clear() async {
    clears++;
    stored = null;
    return const Ok(null);
  }
}

class FakeStatsRepository implements StatsRepository {
  GameStats stored = GameStats();
  bool fail = false;
  int loads = 0;

  /// Segura a próxima operação até o teste liberar.
  Future<void>? gate;

  @override
  Future<Result<GameStats>> load() async {
    loads++;
    return fail ? Err(StateError('leitura')) : Ok(stored);
  }

  @override
  Future<Result<void>> update(GameStats Function(GameStats) change) async {
    await gate;
    if (fail) return Err(StateError('gravação'));
    stored = change(stored);
    return const Ok(null);
  }
}

class FakeModeRepository implements ModeRepository {
  final Map<GameMode, FakeGameRepository> games = {
    for (final m in GameMode.values) m: FakeGameRepository(),
  };

  @override
  FakeGameRepository gameOf(GameMode mode) => games[mode]!;

  final Map<GameMode, FakeStatsRepository> stats = {
    for (final m in GameMode.values)
      if (m != GameMode.training) m: FakeStatsRepository(),
  };

  @override
  FakeStatsRepository? statsOf(GameMode mode) => stats[mode];
}

class FakeDailyRepository implements DailyRepository {
  DailyProgress progress = DailyProgress();
  final Map<DailyPuzzle, FakeGameRepository> games = {};
  bool fail = false;
  int loads = 0;

  @override
  Future<Result<DailyProgress>> load() async {
    loads++;
    return fail ? Err(StateError('leitura')) : Ok(progress);
  }

  @override
  Future<Result<void>> complete(
    DailyPuzzle puzzle, {
    required Future<void> after,
  }) async {
    await after;
    if (fail) return Err(StateError('gravação'));
    progress = progress.complete(puzzle);
    return const Ok(null);
  }

  @override
  Future<Result<void>> acknowledgeRestart() async {
    progress = progress.acknowledged();
    return const Ok(null);
  }

  @override
  Future<Set<Difficulty>> savedOn(DailyDate date) async => {
    for (final MapEntry(:key, :value) in games.entries)
      if (key.date == date && value.stored != null) key.level,
  };

  @override
  FakeGameRepository gameOf(DailyPuzzle puzzle) =>
      games.putIfAbsent(puzzle, FakeGameRepository.new);
}

/// Dá sempre um tabuleiro a uma casa do fim: falta o 4 na casa 2.
class FakeDailySource implements DailyPuzzleSource {
  bool fail = false;
  final List<DailyPuzzle> requested = [];

  @override
  Future<GeneratedPuzzle> generate(DailyPuzzle puzzle) async {
    requested.add(puzzle);
    if (fail) throw StateError('falha simulada');
    return GeneratedPuzzle(
      givens: List.of(puzzleSolution)..[2] = 0,
      solution: puzzleSolution,
    );
  }
}

/// O dia de hoje, que só muda quando o teste manda.
class FakeToday implements Today {
  DailyDate date = DailyDate(2026, 12, 27);

  @override
  DailyDate call() => date;
}

class FakeSettingsRepository implements SettingsRepository {
  Settings stored = Settings.defaults;

  @override
  Future<Settings> load() async => stored;

  @override
  Future<Result<void>> save(Settings settings) async {
    stored = settings;
    return const Ok(null);
  }
}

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

/// Duelos na memória, um pedido por vez, como no arquivo.
class FakeDuelRepository implements DuelRepository {
  DuelBook book = DuelBook();
  bool fail = false;
  int loads = 0;
  Future<void> _tail = Future.syncValue(null);

  @override
  final FakeGameRepository game = FakeGameRepository();

  @override
  Future<Result<DuelBook>> load() async {
    loads++;
    return fail ? Err(StateError('leitura')) : Ok(book);
  }

  @override
  Future<Result<DuelBook>> update(
    FutureOr<DuelBook> Function(DuelBook current) change,
  ) {
    final result = _tail.then((_) async {
      if (fail) return Err<DuelBook>(StateError('gravação'));
      try {
        return Ok(book = await change(book));
      } on Object catch (e, st) {
        return Err<DuelBook>(e, st);
      }
    });
    _tail = result;
    return result;
  }
}

class FakeQrScanner implements QrScanner {
  String? text;
  bool fail = false;

  @override
  Future<String?> scan(String prompt) async =>
      fail ? throw StateError('câmera') : text;
}

class FakeTextSharer implements TextSharer {
  bool fail = false;
  final List<String> sent = [];

  @override
  Future<void> share(String text) async {
    if (fail) throw StateError('envio');
    sent.add(text);
  }
}
