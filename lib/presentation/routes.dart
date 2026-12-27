import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';

/// Caminhos das telas.
abstract final class Routes {
  static const home = '/';
  static const game = '/game';
  static const done = '/done';
  static const settings = '/settings';
  static const stats = '/stats';
  static const daily = '/daily';
  static const duels = '/duel';

  /// Convite ou resultado do duelo [id].
  static String duelPage(String id) => '$duels/$id';
  static String duelGame(String id) => '${duelPage(id)}/play';

  static String dailyGame(DailyPuzzle p) => '$daily/${p.date}/${p.level.name}';
  static String dailyDone(DailyPuzzle p) => '${dailyGame(p)}/done';

  /// O tabuleiro de um caminho do desafio diário; `null` se ele não existir.
  static DailyPuzzle? dailyPuzzle(Map<String, String> parameters) {
    final date = DailyDate.tryParse(parameters['date'] ?? '');
    final level = Difficulty.values.asNameMap()[parameters['level']];
    return date == null || level == null ? null : DailyPuzzle(date, level);
  }
}
