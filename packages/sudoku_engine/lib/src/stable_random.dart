import 'dart:math';

/// Sorteio com a sequência fixada aqui, e não pelo SDK.
///
/// A sequência de `Random(semente)` pode mudar entre versões do Dart. O desafio
/// diário precisa do mesmo tabuleiro em todos os celulares, então usa este: o
/// sfc32, de Chris Doty-Humphrey, só com somas, deslocamentos e "ou exclusivo"
/// em 32 bits, iguais em qualquer processador.
///
/// Mudar qualquer linha daqui muda os tabuleiros de todos os dias.
final class StableRandom implements Random {
  /// A mesma [seed] dá sempre a mesma sequência.
  new(int seed)
    : _a = seed & _mask,
      _b = (seed >> 32) & _mask,
      _c = 0x9E3779B9 {
    // As primeiras saídas ainda lembram a semente; sementes vizinhas (dias
    // seguidos) precisam dar tabuleiros sem relação.
    for (var i = 0; i < 20; i++) {
      _next();
    }
  }

  static const int _mask = 0xFFFFFFFF;

  int _a;
  int _b;
  int _c;
  int _counter = 1;

  /// Próximos 32 bits.
  int _next() {
    final out = (_a + _b + _counter) & _mask;
    _counter = (_counter + 1) & _mask;
    _a = _b ^ (_b >> 9);
    _b = (_c + (_c << 3)) & _mask;
    _c = (((_c << 21) & _mask) | (_c >> 11)) + out & _mask;
    return out;
  }

  @override
  int nextInt(int max) {
    if (max < 1 || max > 1 << 32) {
      throw RangeError.range(max, 1, 1 << 32, 'max');
    }
    // Descarta o fim da faixa que favoreceria os números menores.
    final limit = (1 << 32) - (1 << 32) % max;
    int value;
    do {
      value = _next();
    } while (value >= limit);
    return value % max;
  }

  @override
  double nextDouble() => _next() / (1 << 32);

  @override
  bool nextBool() => _next().isOdd;
}

/// Embaralha [list] no lugar (Fisher–Yates), consumindo [random] sempre na
/// mesma ordem. É o algoritmo atual de `List.shuffle`, que o SDK pode trocar.
void stableShuffle<T>(List<T> list, Random random) {
  for (var n = list.length; n > 1; n--) {
    final i = random.nextInt(n);
    final last = list[n - 1];
    list[n - 1] = list[i];
    list[i] = last;
  }
}
