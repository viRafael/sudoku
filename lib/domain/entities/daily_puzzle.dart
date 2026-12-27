import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/difficulty.dart';

/// Um dia do calendário, sem hora nem fuso.
///
/// As contas usam UTC só por dentro: nele todo dia tem 24 horas, então o
/// horário de verão do celular não pula nem repete um dia.
@immutable
final class DailyDate implements Comparable<DailyDate> {
  /// Lança [ArgumentError] se o dia não existir.
  factory(int year, int month, int day) =>
      _exact(year, month, day) ??
      (throw ArgumentError('data inexistente: $year-$month-$day'));

  const new _(this.year, this.month, this.day);

  /// O dia que o relógio de [time] mostra.
  factory of(DateTime time) => DailyDate._(time.year, time.month, time.day);

  /// Lê o formato de [toString]; `null` se não for uma data válida.
  static DailyDate? tryParse(String text) {
    final match = _iso.firstMatch(text);
    if (match == null) return null;
    return _exact(
      int.parse(match[1]!),
      int.parse(match[2]!),
      int.parse(match[3]!),
    );
  }

  /// `null` se o dia não existir: o [DateTime] passaria 30/02 para março.
  static DailyDate? _exact(int year, int month, int day) {
    final date = DailyDate.of(DateTime.utc(year, month, day));
    return date.month == month && date.day == day && date.year == year
        ? date
        : null;
  }

  static final _iso = RegExp(r'^(\d{4})-(\d\d)-(\d\d)$');

  /// Primeiro dia com desafio: o começo do mês do lançamento.
  static const first = DailyDate._(2026, 12, 1);

  final int year;
  final int month;
  final int day;

  /// Dias desde 1970-01-01.
  int get epochDay =>
      DateTime.utc(year, month, day).millisecondsSinceEpoch ~/
      Duration.millisecondsPerDay;

  int get daysInMonth => DateTime.utc(year, month + 1, 0).day;

  /// Dia da semana, de 0 (domingo) a 6 (sábado).
  int get weekday => DateTime.utc(year, month, day).weekday % 7;

  /// O dia em UTC, só para formatar o texto da data.
  DateTime get asDateTime => DateTime.utc(year, month, day);

  DailyDate get monthStart => DailyDate._(year, month, 1);

  /// O dia [day] deste mês.
  DailyDate withDay(int day) => DailyDate(year, month, day);

  /// O primeiro dia do mês [months] meses depois (ou antes, se negativo).
  DailyDate addMonths(int months) =>
      DailyDate.of(DateTime.utc(year, month + months));

  /// Este dia tem desafio aberto quando hoje é [today]: já chegou e não é
  /// anterior a [first].
  bool isOpen(DailyDate today) => this >= first && this <= today;

  bool operator <(DailyDate other) => compareTo(other) < 0;
  bool operator >(DailyDate other) => compareTo(other) > 0;
  bool operator <=(DailyDate other) => compareTo(other) <= 0;
  bool operator >=(DailyDate other) => compareTo(other) >= 0;

  @override
  int compareTo(DailyDate other) => epochDay.compareTo(other.epochDay);

  @override
  bool operator ==(Object other) =>
      other is DailyDate &&
      other.year == year &&
      other.month == month &&
      other.day == day;

  @override
  int get hashCode => Object.hash(year, month, day);

  /// `2026-12-27`. Vai para nomes de arquivo e chaves: não pode mudar.
  @override
  String toString() =>
      '${'$year'.padLeft(4, '0')}-${'$month'.padLeft(2, '0')}-'
      '${'$day'.padLeft(2, '0')}';
}

/// Um tabuleiro do desafio diário: um dia e um nível.
@immutable
final class DailyPuzzle {
  const new(this.date, this.level);

  final DailyDate date;
  final Difficulty level;

  @override
  bool operator ==(Object other) =>
      other is DailyPuzzle && other.date == date && other.level == level;

  @override
  int get hashCode => Object.hash(date, level);

  @override
  String toString() => '$date-${level.name}';
}
