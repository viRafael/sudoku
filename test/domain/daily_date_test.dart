import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/services/today.dart';

/// O CI repete este arquivo em fusos com horário de verão, inclusive nos que
/// mudam a hora à meia-noite.
void main() {
  test('o dia vira à meia-noite do relógio do celular', () {
    var now = DateTime(2026, 12, 31, 23, 59, 59, 999);
    final today = SystemToday(() => now);
    expect(today(), DailyDate(2026, 12, 31));
    now = DateTime(2027);
    expect(today(), DailyDate(2027, 1, 1));
  });

  test('no mesmo instante, cada fuso tem o seu dia; vale o do celular', () {
    // 2026-12-27 às 10h em Londres.
    final instant = DateTime.utc(2026, 12, 27, 10);
    DailyDate at(int offset) =>
        DailyDate.of(instant.add(Duration(hours: offset)));
    expect(at(-3), DailyDate(2026, 12, 27));
    expect(at(-11), DailyDate(2026, 12, 26));
    expect(at(14), DailyDate(2026, 12, 28));
  });

  test('de hora em hora, por 10 anos, nenhum dia é pulado ou repetido', () {
    // Horas locais: passa pelas mudanças do horário de verão do fuso do
    // aparelho.
    final end = DateTime(2036);
    var time = DateTime(2026, 12);
    var last = DailyDate.of(time).epochDay;
    while (time.isBefore(end)) {
      time = time.add(const Duration(hours: 1));
      final day = DailyDate.of(time).epochDay;
      expect(day - last, anyOf(0, 1), reason: '$time');
      last = day;
    }
    expect(last, DailyDate(2036, 1, 1).epochDay);
  });

  test('29 de fevereiro existe só nos anos bissextos', () {
    expect(DailyDate(2028, 2, 1).daysInMonth, 29);
    expect(DailyDate(2027, 2, 1).daysInMonth, 28);
    final leap = DailyDate(2028, 2, 29);
    expect(leap.epochDay - DailyDate(2028, 2, 28).epochDay, 1);
    expect(DailyDate(2028, 3, 1).epochDay - leap.epochDay, 1);
    expect(() => DailyDate(2027, 2, 29), throwsArgumentError);
  });

  test('só abre do mês do lançamento até hoje', () {
    final today = DailyDate(2027, 1, 10);
    expect(DailyDate.first, DailyDate.first.monthStart);
    expect(DailyDate(2026, 11, 30).isOpen(today), isFalse);
    expect(DailyDate.first.isOpen(today), isTrue);
    expect(today.isOpen(today), isTrue);
    expect(DailyDate(2027, 1, 11).isOpen(today), isFalse);
    // Relógio do celular atrasado para antes do lançamento: nada abre.
    expect(DailyDate.first.isOpen(DailyDate(2020, 5, 5)), isFalse);
  });

  test('meses, dia da semana e ordem', () {
    expect(DailyDate(2026, 12, 27).weekday, 0); // domingo
    expect(DailyDate(2027, 1, 2).weekday, 6); // sábado
    expect(DailyDate(2026, 12, 31).addMonths(1), DailyDate(2027, 1, 1));
    expect(DailyDate(2027, 1, 31).addMonths(-1), DailyDate(2026, 12, 1));
    expect(DailyDate(2026, 12, 9) < DailyDate(2026, 12, 10), isTrue);
    expect(DailyDate(2027, 1, 1) > DailyDate(2026, 12, 31), isTrue);
  });

  test('o texto vai e volta; datas malformadas viram null', () {
    final date = DailyDate(2027, 3, 4);
    expect('$date', '2027-03-04');
    expect(DailyDate.tryParse('2027-03-04'), date);
    for (final bad in [
      '',
      '2027-3-4',
      '2027-02-29',
      '2027-13-01',
      '2027-00-10',
      '2027-03-04x',
      '../saved',
    ]) {
      expect(DailyDate.tryParse(bad), isNull, reason: bad);
    }
  });
}
