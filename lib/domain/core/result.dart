import 'package:meta/meta.dart';

/// Resultado tipado de uma operação que pode falhar.
///
/// Os repositórios devolvem [Result] em vez de lançar exceções, para que
/// falhas de I/O nunca cheguem à interface.
@immutable
sealed class Result<T> {
  const new();

  /// Valor em caso de sucesso, ou `null` em caso de falha.
  T? get valueOrNull => switch (this) {
    Ok<T>(:final value) => value,
    Err<T>() => null,
  };

  bool get isOk => this is Ok<T>;
}

/// Sucesso com [value].
final class Ok<T> extends Result<T> {
  const new(this.value);

  final T value;

  @override
  bool operator ==(Object other) => other is Ok<T> && other.value == value;

  @override
  int get hashCode => value.hashCode;

  @override
  String toString() => 'Ok($value)';
}

/// Falha, com a causa para registro.
final class Err<T> extends Result<T> {
  const new(this.error, [this.stackTrace]);

  final Object error;
  final StackTrace? stackTrace;

  @override
  String toString() => 'Err($error)';
}
