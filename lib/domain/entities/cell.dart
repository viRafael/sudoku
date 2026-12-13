import 'package:meta/meta.dart';

/// Uma célula do tabuleiro.
///
/// Qualquer número inserido é definitivo: não existe número provisório. As
/// anotações de lápis ficam em [notes], uma máscara de 9 bits (bit 0 = 1).
@immutable
final class Cell {
  const new({this.value = 0, this.isGiven = false, this.notes = 0})
    : assert(value >= 0 && value <= 9, 'valor entre 0 e 9'),
      assert(notes >= 0 && notes <= 0x1FF, 'máscara de 9 bits'),
      assert(!isGiven || value != 0, 'pista sem valor');

  /// Pista inicial fixa.
  const new given(int value) : this(value: value, isGiven: true);

  /// Célula vazia.
  static const empty = Cell();

  /// 0 quando vazia; 1 a 9 quando preenchida.
  final int value;

  /// Pista inicial: não pode ser alterada nem apagada.
  final bool isGiven;

  /// Candidatos anotados a lápis.
  final int notes;

  bool get isEmpty => value == 0;

  bool get hasNotes => notes != 0;

  bool hasNote(int n) => notes & _bit(n) != 0;

  /// Candidatos anotados, em ordem crescente.
  List<int> get noteList => [
    for (var n = 1; n <= 9; n++)
      if (hasNote(n)) n,
  ];

  /// Célula com [v] como número definitivo; o rascunho é descartado.
  Cell withValue(int v) => Cell(value: v, isGiven: isGiven);

  /// Liga ou desliga o candidato [n].
  Cell toggleNote(int n) =>
      Cell(value: value, isGiven: isGiven, notes: notes ^ _bit(n));

  /// Célula sem número e sem rascunho. Pistas não são apagadas: quem chama
  /// verifica [isGiven] antes.
  Cell cleared() => Cell.empty;

  static int _bit(int n) {
    if (n < 1 || n > 9) {
      throw RangeError.range(n, 1, 9, 'n');
    }
    return 1 << (n - 1);
  }

  @override
  bool operator ==(Object other) =>
      other is Cell &&
      other.value == value &&
      other.isGiven == isGiven &&
      other.notes == notes;

  @override
  int get hashCode => Object.hash(value, isGiven, notes);

  @override
  String toString() =>
      isGiven ? 'Cell.given($value)' : 'Cell(value: $value, notes: $noteList)';
}
