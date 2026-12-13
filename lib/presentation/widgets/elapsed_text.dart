import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/presentation/controllers/game_controller.dart';
import 'package:sudoku/presentation/formatting.dart';

/// Mostra o tempo de jogo e se atualiza a cada segundo enquanto o
/// cronômetro corre. O valor vem do controlador (tempo acumulado + Stopwatch),
/// então os ticks só redesenham, sem somar nada.
class ElapsedText extends ConsumerStatefulWidget {
  const new({required this.builder, super.key});

  final Widget Function(BuildContext context, String time) builder;

  @override
  ConsumerState<ElapsedText> createState() => _ElapsedTextState();
}

class _ElapsedTextState extends ConsumerState<ElapsedText> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && ref.read(gameControllerProvider.notifier).isRunning) {
        setState(() {});
      }
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Reconstrói também quando a partida muda (pausa, retomada).
    ref.watch(gameControllerProvider);
    final elapsed = ref.read(gameControllerProvider.notifier).elapsed;
    return widget.builder(context, formatElapsed(elapsed));
  }
}
