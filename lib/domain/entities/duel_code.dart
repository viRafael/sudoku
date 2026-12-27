import 'package:meta/meta.dart';
import 'package:sudoku/domain/entities/difficulty.dart';

/// Como uma pessoa terminou o duelo.
@immutable
final class DuelResult {
  const new({
    required this.time,
    this.mistakes = 0,
    this.gaveUp = false,
    this.approximate = false,
  });

  /// Tempo em segundos inteiros: é com eles que os resultados se comparam.
  final Duration time;

  /// Números errados. Só informa: errar não soma tempo.
  final int mistakes;
  final bool gaveUp;

  /// O aparelho reiniciou durante o duelo, e parte do tempo veio da hora do
  /// celular.
  final bool approximate;

  @override
  bool operator ==(Object other) =>
      other is DuelResult &&
      other.time == time &&
      other.mistakes == mistakes &&
      other.gaveUp == gaveUp &&
      other.approximate == approximate;

  @override
  int get hashCode => Object.hash(time, mistakes, gaveUp, approximate);

  @override
  String toString() =>
      'DuelResult(${time.inSeconds} s, $mistakes erros'
      '${gaveUp ? ', desistiu' : ''}${approximate ? ', aproximado' : ''})';
}

/// O que uma pessoa manda para a outra num duelo.
@immutable
sealed class DuelCode {
  const new(this.id);

  /// Identificador do duelo: 16 dígitos hexadecimais.
  final String id;
}

/// Convite para jogar um tabuleiro.
final class DuelInvite extends DuelCode {
  new(super.id, {required this.level, required List<int> givens})
    : givens = List<int>.unmodifiable(givens);

  final Difficulty level;

  /// Pistas (81 valores, 0 = vazia). A solução não viaja.
  final List<int> givens;

  @override
  bool operator ==(Object other) =>
      other is DuelInvite &&
      other.runtimeType == runtimeType &&
      other.id == id &&
      other.level == level &&
      other.givens.join() == givens.join();

  @override
  int get hashCode => Object.hash(id, level, givens.join());
}

/// Convite que também leva o resultado do duelo anterior.
final class DuelRematch extends DuelInvite {
  new(
    super.id, {
    required super.level,
    required super.givens,
    required this.previous,
    this.started = false,
  });

  final DuelReport previous;

  /// Quem a criou já começou a jogá-la.
  final bool started;

  @override
  bool operator ==(Object other) =>
      super == other &&
      other is DuelRematch &&
      other.previous == previous &&
      other.started == started;

  @override
  int get hashCode => Object.hash(super.hashCode, previous, started);
}

/// Resultado de quem criou o convite ([fromHost]) ou de quem o recebeu.
final class DuelReport extends DuelCode {
  const new(super.id, {required this.fromHost, required this.result});

  final bool fromHost;
  final DuelResult result;

  @override
  bool operator ==(Object other) =>
      other is DuelReport &&
      other.id == id &&
      other.fromHost == fromHost &&
      other.result == result;

  @override
  int get hashCode => Object.hash(id, fromHost, result);
}
