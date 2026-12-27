import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';

/// Os níveis do desafio diário concluídos em cada dia. Só isso: sem tempos,
/// sem contagem de dias e sem sequência.
@immutable
final class DailyProgress {
  new([Map<DailyDate, Set<Difficulty>> days = const {}])
    : days = Map.unmodifiable({
        for (final MapEntry(:key, :value) in days.entries)
          if (value.isNotEmpty) key: Set<Difficulty>.unmodifiable(value),
      });

  /// Só os dias com algum nível concluído.
  final Map<DailyDate, Set<Difficulty>> days;

  Set<Difficulty> on(DailyDate date) => days[date] ?? const {};

  bool isDone(DailyPuzzle p) => on(p.date).contains(p.level);

  /// Marca [p] como concluído. Devolve a própria instância se já estava.
  DailyProgress complete(DailyPuzzle p) => isDone(p)
      ? this
      : DailyProgress({
          ...days,
          p.date: {...on(p.date), p.level},
        });

  @override
  bool operator ==(Object other) =>
      other is DailyProgress &&
      other.days.length == days.length &&
      days.entries.every((e) {
        final theirs = other.on(e.key);
        return theirs.length == e.value.length && theirs.containsAll(e.value);
      });

  @override
  int get hashCode => Object.hashAllUnordered([
    for (final MapEntry(:key, :value) in days.entries)
      Object.hash(key, Object.hashAllUnordered(value)),
  ]);
}
