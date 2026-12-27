import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';

/// Os níveis do desafio diário concluídos em cada dia. Só isso: sem tempos,
/// sem contagem de dias e sem sequência.
@immutable
final class DailyProgress {
  new([Map<DailyDate, Set<Difficulty>> days = const {}, this.restarted = false])
    : days = Map.unmodifiable({
        for (final MapEntry(:key, :value) in days.entries)
          if (value.isNotEmpty) key: Set<Difficulty>.unmodifiable(value),
      });

  /// Só os dias com algum nível concluído.
  final Map<DailyDate, Set<Difficulty>> days;

  /// As marcas recomeçaram porque o arquivo anterior estava ilegível, e a
  /// pessoa ainda não foi avisada.
  final bool restarted;

  /// A pessoa já viu o aviso de [restarted].
  DailyProgress acknowledged() => restarted ? DailyProgress(days) : this;

  Set<Difficulty> on(DailyDate date) => days[date] ?? const {};

  bool isDone(DailyPuzzle p) => on(p.date).contains(p.level);

  /// Marca [p] como concluído. Devolve a própria instância se já estava.
  DailyProgress complete(DailyPuzzle p) => isDone(p)
      ? this
      : DailyProgress({
          ...days,
          p.date: {...on(p.date), p.level},
        }, restarted);

  @override
  bool operator ==(Object other) =>
      other is DailyProgress &&
      other.restarted == restarted &&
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
