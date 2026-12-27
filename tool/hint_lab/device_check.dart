import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/data/services/engine_daily_source.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/domain/services/daily_puzzle_source.dart';

import 'daily_check.dart';
import 'qr_samples.dart';

/// Mede o desafio diário, confere os tabuleiros fixos e lê QR neste aparelho.
/// "Copiar resultados" leva tudo num texto só.
class DeviceCheckPage extends StatefulWidget {
  const new({
    this.source = const EngineDailySource(),
    this.count = 200,
    super.key,
  });

  static const title = 'Teste no celular';
  static const channel = MethodChannel('io.github.virafael.sudoku/teste');

  static const measureKey = Key('device-measure');
  static const boardsKey = Key('device-boards');
  static const scanKey = Key('device-scan');
  static const copyKey = Key('device-copy');

  final DailyPuzzleSource source;

  /// Dias por nível.
  final int count;

  @override
  State<DeviceCheckPage> createState() => _DeviceCheckPageState();
}

class _DeviceCheckPageState extends State<DeviceCheckPage> {
  final List<DailyTiming> _timings = [];
  String? _boards;
  final Map<String, bool> _read = {for (final k in qrSamples.keys) k: false};
  String? _lastScan;

  /// O que está rodando agora.
  String? _busy;

  static String get _device => [
    if (kReleaseMode) 'release' else 'debug (os tempos não valem)',
    '${Abi.current()}',
    '${Platform.numberOfProcessors} núcleos',
    Platform.operatingSystemVersion,
  ].join(', ');

  String get _report => [
    'Sudoku Teste: $_device',
    'Geração do diário, ${widget.count} por nível:',
    if (_timings.isEmpty) '  não medida',
    for (final t in _timings) '  ${t.report}',
    'Tabuleiros fixos: ${_boards ?? 'não conferidos'}',
    for (final MapEntry(:key, :value) in _read.entries)
      'QR, $key: ${value ? 'lido certo' : 'não lido'}',
    'Última leitura: ${_lastScan ?? 'nenhuma'}',
  ].join('\n');

  Future<void> _measure() async {
    _timings.clear();
    for (final level in Difficulty.values) {
      setState(() => _busy = 'Medindo ${_timings.length + 1} de 4…');
      final timing = await measureDaily(widget.source, level, widget.count);
      if (!mounted) return;
      _timings.add(timing);
    }
    setState(() => _busy = null);
  }

  Future<void> _checkBoards() async {
    setState(() => _busy = 'Conferindo os tabuleiros…');
    final wrong = await wrongBoards(widget.source);
    if (!mounted) return;
    setState(() {
      _busy = null;
      _boards = wrong.isEmpty
          ? 'OK, $fixedBoardCount de $fixedBoardCount iguais'
          : 'DIFERENTES: ${wrong.join('; ')}';
    });
  }

  Future<void> _scan() async {
    String? text;
    String? error;
    try {
      text = await DeviceCheckPage.channel.invokeMethod<String>('scanQr');
    } on PlatformException catch (e) {
      error = e.message ?? e.code;
    } on MissingPluginException {
      error = 'sem leitor neste build';
    }
    if (!mounted) return;
    setState(() {
      if (error != null) {
        _lastScan = 'ERRO: $error';
      } else if (text == null) {
        _lastScan = 'fechado sem ler';
      } else {
        final name = [
          for (final MapEntry(:key, :value) in qrSamples.entries)
            if (value == text) key,
        ].firstOrNull;
        if (name != null) _read[name] = true;
        _lastScan = name == null ? 'OUTRO TEXTO: $text' : '$name, certo';
      }
    });
  }

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: _report));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(const SnackBar(content: Text('Resultados copiados')));
  }

  @override
  Widget build(BuildContext context) {
    final busy = _busy != null;
    Widget button(Key key, String label, VoidCallback action) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FilledButton(
        key: key,
        onPressed: busy ? null : action,
        child: Text(label),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text(DeviceCheckPage.title)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Na medição, deixe a tela acesa e o app aberto até o fim. Pode '
              'levar alguns minutos.',
            ),
            const SizedBox(height: 16),
            button(DeviceCheckPage.measureKey, 'Medir a geração', _measure),
            button(
              DeviceCheckPage.boardsKey,
              'Conferir os tabuleiros fixos',
              _checkBoards,
            ),
            button(DeviceCheckPage.scanKey, 'Abrir o leitor de QR', _scan),
            button(DeviceCheckPage.copyKey, 'Copiar resultados', _copy),
            if (_busy case final text?) ...[
              Text(text),
              const SizedBox(height: 8),
              const LinearProgressIndicator(),
            ],
            const SizedBox(height: 16),
            SelectableText(_report),
          ],
        ),
      ),
    );
  }
}
