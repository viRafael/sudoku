/// Lê um QR com a câmera. Nenhuma imagem é guardada.
abstract interface class QrScanner {
  /// O texto lido, ou `null` se a pessoa voltar sem ler. [prompt] aparece sobre
  /// a câmera. Lança uma exceção sem câmera ou sem permissão.
  Future<String?> scan(String prompt);
}
