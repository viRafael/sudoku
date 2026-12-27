import 'package:sudoku/domain/services/clock.dart';

/// O tempo do duelo como relógio da partida: [now] é o tempo decorrido, e não
/// só um valor para comparar. Negativo durante a contagem regressiva.
///
/// O relógio do app para quando o celular dorme, então [sync] acerta o valor
/// com o do aparelho ao abrir e a cada volta ao app.
class DuelClock implements Clock {
  new(this._ticker) : _since = _ticker.now();

  final Clock _ticker;
  Duration _since;
  Duration _elapsed = Duration.zero;

  void sync(Duration elapsed) {
    _elapsed = elapsed;
    _since = _ticker.now();
  }

  @override
  Duration now() => _elapsed + (_ticker.now() - _since);
}
