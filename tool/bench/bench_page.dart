import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'bench.dart';

/// Um botão, o resultado de cada nível e "Copiar".
class BenchPage extends StatefulWidget {
  const new({this.count = 200, this.useIsolate = true, super.key});

  /// Tabuleiros por nível.
  final int count;

  /// Desligado em testes de widget, onde o tempo é simulado.
  final bool useIsolate;

  @override
  State<BenchPage> createState() => _BenchPageState();
}

class _BenchPageState extends State<BenchPage> {
  final List<BenchResult> _results = [];
  String? _running;

  static String get _mode => kReleaseMode
      ? 'release'
      : kProfileMode
      ? 'profile'
      : 'debug (NÃO vale como medição)';

  String get _report => [
    'Sudoku, medição da geração ($_mode)',
    Platform.operatingSystemVersion,
    '${Platform.numberOfProcessors} núcleos, ${widget.count} por nível',
    for (final r in _results) r.report,
  ].join('\n');

  Future<void> _start() async {
    setState(_results.clear);
    for (final name in benchProfiles.keys) {
      setState(() => _running = name);
      final count = widget.count;
      final result = widget.useIsolate
          ? await _inIsolate(name, count)
          : measure(name, count);
      if (!mounted) return;
      setState(() => _results.add(result));
    }
    setState(() => _running = null);
  }

  /// Estático: a função enviada ao Isolate não pode levar a tela junto.
  static Future<BenchResult> _inIsolate(String name, int count) =>
      Isolate.run(() => measure(name, count));

  @override
  Widget build(BuildContext context) {
    final running = _running;
    final done = running == null && _results.isNotEmpty;
    return Scaffold(
      appBar: AppBar(title: const Text('Sudoku Medição')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Deixe a tela acesa e este app aberto até o fim. Pode levar '
              'alguns minutos.',
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: running == null ? _start : null,
              child: Text(running == null ? 'Medir' : 'Medindo: $running…'),
            ),
            if (running != null) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: _results.length / benchProfiles.length,
              ),
            ],
            if (_results.isNotEmpty) ...[
              const SizedBox(height: 16),
              SelectableText(_report),
            ],
            if (done) ...[
              const SizedBox(height: 16),
              OutlinedButton(
                onPressed: () =>
                    Clipboard.setData(ClipboardData(text: _report)),
                child: const Text('Copiar resultado'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
