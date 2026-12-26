/// Relógio que só anda para a frente, para medir o tempo de jogo.
///
/// O valor de [now] não é uma data: só a diferença entre duas leituras tem
/// sentido. Assim, acertar a hora do celular não muda o tempo da partida.
abstract interface class Clock {
  Duration now();
}

/// Relógio do sistema, sobre um [Stopwatch] que nunca para.
class SystemClock implements Clock {
  new() : _stopwatch = Stopwatch()..start();

  final Stopwatch _stopwatch;

  @override
  Duration now() => _stopwatch.elapsed;
}
