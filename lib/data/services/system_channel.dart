import 'package:flutter/services.dart';
import 'package:sudoku/domain/services/boot_clock.dart';
import 'package:sudoku/domain/services/qr_scanner.dart';
import 'package:sudoku/domain/services/text_sharer.dart';

/// Conversa com o `SystemChannel.kt`: relógios do aparelho, envio de texto e
/// leitor de QR.
class SystemChannel implements BootClock, TextSharer, QrScanner {
  const new();

  static const channel = MethodChannel('io.github.virafael.sudoku/system');

  @override
  Future<BootReading> now() async {
    final values = await channel.invokeMapMethod<String, int>('bootClock');
    return BootReading(
      wall: DateTime.fromMillisecondsSinceEpoch(values!['wallMs']!),
      boot: Duration(milliseconds: values['bootMs']!),
      bootCount: values['bootCount']!,
    );
  }

  @override
  Future<void> share(String text) =>
      channel.invokeMethod<void>('shareText', text);

  @override
  Future<String?> scan(String prompt) =>
      channel.invokeMethod<String>('scanQr', prompt);
}
