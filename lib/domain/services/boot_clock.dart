import 'package:meta/meta.dart';

/// Leitura dos relógios do aparelho num instante.
@immutable
final class BootReading {
  const new({required this.wall, required this.boot, required this.bootCount});

  /// Hora do celular. A pessoa pode alterá-la.
  final DateTime wall;

  /// Tempo desde que o aparelho ligou, inclusive dormindo. Não muda com a hora
  /// do celular e recomeça a cada reinício.
  final Duration boot;

  /// Quantas vezes o aparelho já ligou.
  final int bootCount;
}

/// Relógios que continuam certos com o app fechado, para o tempo do duelo.
abstract interface class BootClock {
  /// Lança uma exceção se o aparelho não responder.
  Future<BootReading> now();
}
