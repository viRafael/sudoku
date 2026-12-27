import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sudoku/data/services/system_channel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    messenger.setMockMethodCallHandler(SystemChannel.channel, (call) async {
      calls.add(call);
      return call.method == 'bootClock'
          ? {'wallMs': 1798372800000, 'bootMs': 86400000, 'bootCount': 41}
          : null;
    });
  });
  tearDown(
    () => messenger.setMockMethodCallHandler(SystemChannel.channel, null),
  );

  test('lê os relógios do aparelho', () async {
    final now = await const SystemChannel().now();
    expect(now.wall.millisecondsSinceEpoch, 1798372800000);
    expect(now.boot, const Duration(days: 1));
    expect(now.bootCount, 41);
  });

  test('envia o texto inteiro', () async {
    await const SystemChannel().share('oi\nSUDOKU:X');
    expect(calls.single.method, 'shareText');
    expect(calls.single.arguments, 'oi\nSUDOKU:X');
  });

  test('sem o canal, falha em vez de inventar um tempo', () {
    messenger.setMockMethodCallHandler(SystemChannel.channel, null);
    expect(const SystemChannel().now(), throwsA(isA<Exception>()));
  });

  test('os canais têm os mesmos nomes no Kotlin e no Dart', () {
    final kotlin = File(
      'android/app/src/main/kotlin/io/github/virafael/sudoku/SystemChannel.kt',
    ).readAsStringSync();
    final dart = File('lib/data/services/system_channel.dart')
        .readAsStringSync();
    for (final name in [
      'io.github.virafael.sudoku/system',
      'bootClock',
      'shareText',
      'scanQr',
      'wallMs',
      'bootMs',
      'bootCount',
    ]) {
      expect(kotlin, contains('"$name"'), reason: name);
      expect(dart, contains("'$name'"), reason: name);
    }
  });
}
