import 'package:sudoku/domain/entities/daily_puzzle.dart';

/// Diz que dia é hoje.
abstract interface class Today {
  DailyDate call();
}

/// O dia do calendário do celular, no fuso dele.
class SystemToday implements Today {
  const new([this._now = DateTime.now]);

  final DateTime Function() _now;

  @override
  DailyDate call() => DailyDate.of(_now());
}
