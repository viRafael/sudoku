import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show FutureProviderFamily;
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/daily_progress.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/usecases/open_daily_calendar.dart';
import 'package:sudoku/presentation/di.dart';

/// Dias concluídos. Lidos só com o calendário aberto, nunca ao abrir o app.
final FutureProvider<Result<DailyProgress>> dailyProgressProvider =
    FutureProvider.autoDispose(
      (ref) => OpenDailyCalendar(ref.watch(dailyRepositoryProvider))(),
    );

/// Níveis de um dia com partida em andamento.
final FutureProviderFamily<Set<Difficulty>, DailyDate> dailySavedProvider =
    FutureProvider.autoDispose.family(
      (ref, date) => ref.watch(dailyRepositoryProvider).savedOn(date),
    );
