/// Envia um texto por outro app, escolhido pela pessoa.
abstract interface class TextSharer {
  /// Lança uma exceção se o sistema não puder abrir a escolha.
  Future<void> share(String text);
}
