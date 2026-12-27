import 'package:material_ui/material_ui.dart';
import 'package:qr/qr.dart';

/// O QR de [text], sempre preto no branco, que é o que os leitores esperam,
/// também no tema escuro.
class QrView extends StatelessWidget {
  const new({required this.text, required this.label, super.key});

  final String text;

  /// O que o leitor de tela diz.
  final String label;

  static const double size = 224;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: label,
    child: Center(
      child: Container(
        width: size,
        height: size,
        // Quatro módulos de margem, como o padrão pede.
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
        ),
        child: CustomPaint(painter: _QrPainter(qrImageOf(text), text)),
      ),
    ),
  );
}

/// Monta o QR de [text]. Das oito máscaras, que mudam o desenho e não o
/// conteúdo, usa a que tem menos falsos cantos: com eles, o ZXing às vezes não
/// acha o código.
QrImage qrImageOf(String text) {
  final code = QrCode(payload: QrPayload.fromString(text));
  final standard = QrImage(code);
  var best = standard;
  var fewest = falseFinders(standard);
  for (var mask = 0; mask < 8 && fewest > 0; mask++) {
    final image = QrImage.withMaskPattern(code, mask);
    final count = falseFinders(image);
    if (count < fewest) (best, fewest) = (image, count);
  }
  return best;
}

/// Quantas casas, fora dos três cantos, têm a proporção 1:1:3:1:1 na
/// horizontal e na vertical.
@visibleForTesting
int falseFinders(QrImage image) {
  final n = image.moduleCount;
  bool dark(int row, int col) =>
      row >= 0 && col >= 0 && row < n && col < n && image.isDark(row, col);
  bool pattern(bool Function(int offset) at) =>
      !at(-4) &&
      at(-3) &&
      !at(-2) &&
      at(-1) &&
      at(0) &&
      at(1) &&
      !at(2) &&
      at(3) &&
      !at(4);
  var count = 0;
  for (var row = 0; row < n; row++) {
    for (var col = 0; col < n; col++) {
      final top = row < 7;
      final left = col < 7;
      if ((top && (left || col >= n - 7)) || (row >= n - 7 && left)) continue;
      if (pattern((d) => dark(row, col + d)) &&
          pattern((d) => dark(row + d, col))) {
        count++;
      }
    }
  }
  return count;
}

class _QrPainter extends CustomPainter {
  const new(this.image, this.text);

  final QrImage image;
  final String text;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.black
      ..isAntiAlias = false;
    final n = image.moduleCount;
    final unit = size.shortestSide / n;
    for (var row = 0; row < n; row++) {
      for (var col = 0; col < n; col++) {
        if (!image.isDark(row, col)) continue;
        canvas.drawRect(
          Rect.fromLTRB(
            col * unit,
            row * unit,
            (col + 1) * unit,
            (row + 1) * unit,
          ),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter oldDelegate) => oldDelegate.text != text;
}
