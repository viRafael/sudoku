import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/core/result.dart';
import 'package:sudoku/domain/entities/daily_progress.dart';
import 'package:sudoku/domain/entities/daily_puzzle.dart';
import 'package:sudoku/domain/entities/difficulty.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/daily_providers.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/formatting.dart';
import 'package:sudoku/presentation/routes.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';

/// Calendário do desafio diário e os quatro níveis do dia escolhido.
///
/// Um dia concluído ganha uma marca; os outros não dizem nada. Sem sequência,
/// sem dias perdidos (PRD, princípio de pouca gamificação).
class DailyScreen extends ConsumerStatefulWidget {
  const new({super.key});

  static const previousKey = Key('daily-previous');
  static const nextKey = Key('daily-next');
  static Key dayKey(DailyDate date) => Key('daily-$date');
  static Key levelKey(Difficulty d) => Key('daily-level-${d.name}');

  @override
  ConsumerState<DailyScreen> createState() => _DailyScreenState();
}

class _DailyScreenState extends ConsumerState<DailyScreen> {
  late DailyDate _today = ref.read(todayProvider)();
  late DailyDate _month;

  /// Dia escolhido; `null` se o celular está numa data sem desafio.
  DailyDate? _selected;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _select(_today);
    // O dia pode ter virado, ou a data mudado, com o app fora da tela.
    _lifecycle = AppLifecycleListener(onShow: _refreshToday);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  void _select(DailyDate date) {
    _selected = date.isOpen(_today) ? date : null;
    _month = (_selected ?? DailyDate.first).monthStart;
  }

  /// [follow]: quem estava em "hoje" passa para o novo dia. Ao voltar de uma
  /// partida não, para a pessoa ver o dia que acabou de jogar.
  void _refreshToday({bool follow = true}) {
    final today = ref.read(todayProvider)();
    if (today == _today) return;
    setState(() {
      final selected = _selected;
      final wasToday = selected == _today;
      _today = today;
      // Quem escolheu outro dia fica nele, se ele ainda existir para o relógio
      // do celular.
      if (selected == null || !selected.isOpen(today) || (follow && wasToday)) {
        _select(today);
      }
    });
  }

  void _showMonth(DailyDate month) => setState(() {
    _month = month;
    _selected = _today.monthStart == month ? _today : month;
  });

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    // Relido a cada volta de uma partida, que pode ter passado da meia-noite.
    ref.listen(dailyProgressProvider, (_, _) => _refreshToday(follow: false));
    final result = ref.watch(dailyProgressProvider).value;
    final progress = result?.valueOrNull ?? DailyProgress();
    final selected = _selected;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
          children: [
            TopBar(
              leading: IconAction(
                icon: Icons.arrow_back,
                size: 20,
                tooltip: l.back,
                onPressed: () => Navigator.of(context).maybePop(),
              ),
              title: Semantics(
                header: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(l.dailyChallenge),
                ),
              ),
            ),
            const SizedBox(height: SudokuTokens.space2),
            if (selected == null)
              _Note(l.dailyWrongDate)
            else ...[
              if (result is Err) _Note(l.dailyUnavailable),
              if (progress.restarted) _Note(l.dailyRestarted),
              _MonthBar(
                title: capitalize(l.dailyMonth(_month.asDateTime)),
                onPrevious: _month > DailyDate.first
                    ? () => _showMonth(_month.addMonths(-1))
                    : null,
                onNext: _month < _today.monthStart
                    ? () => _showMonth(_month.addMonths(1))
                    : null,
              ),
              _MonthGrid(
                month: _month,
                today: _today,
                selected: selected,
                progress: progress,
                onSelect: (date) => setState(() => _selected = date),
              ),
              const SizedBox(height: SudokuTokens.space4),
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Semantics(
                  header: true,
                  liveRegion: true,
                  child: Text(
                    capitalize(l.dailyDate(selected.asDateTime)),
                    style: SudokuTokens.button.copyWith(color: t.ink),
                  ),
                ),
              ),
              _DayLevels(
                date: selected,
                done: progress.on(selected),
                saved: ref.watch(dailySavedProvider(selected)).value ?? {},
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MonthBar extends StatelessWidget {
  const new({
    required this.title,
    required this.onPrevious,
    required this.onNext,
  });

  final String title;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Row(
      children: [
        _MonthButton(
          key: DailyScreen.previousKey,
          icon: Icons.chevron_left,
          tooltip: l.dailyPreviousMonth,
          onPressed: onPrevious,
        ),
        Expanded(
          child: Semantics(
            header: true,
            liveRegion: true,
            child: Text(
              title,
              textAlign: TextAlign.center,
              style: SudokuTokens.button.copyWith(
                color: SudokuTokens.of(context).ink,
              ),
            ),
          ),
        ),
        _MonthButton(
          key: DailyScreen.nextKey,
          icon: Icons.chevron_right,
          tooltip: l.dailyNextMonth,
          onPressed: onNext,
        ),
      ],
    );
  }
}

/// Some quando não há mês para esse lado, guardando o lugar.
class _MonthButton extends StatelessWidget {
  const new({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    super.key,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => onPressed == null
      ? const SizedBox.square(dimension: SudokuTokens.minTouch)
      : IconAction(icon: icon, tooltip: tooltip, onPressed: onPressed);
}

class _MonthGrid extends StatelessWidget {
  const new({
    required this.month,
    required this.today,
    required this.selected,
    required this.progress,
    required this.onSelect,
  });

  final DailyDate month;
  final DailyDate today;
  final DailyDate selected;
  final DailyProgress progress;
  final ValueChanged<DailyDate> onSelect;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    final material = MaterialLocalizations.of(context);
    final firstWeekday = material.firstDayOfWeekIndex;
    final lead = (month.weekday - firstWeekday) % 7;
    final weeks = ((lead + month.daysInMonth) / 7).ceil();
    return Column(
      children: [
        // Cada dia já se apresenta por inteiro ao leitor de tela.
        ExcludeSemantics(
          child: Row(
            children: [
              for (var i = 0; i < 7; i++)
                Expanded(
                  child: Text(
                    material.narrowWeekdays[(firstWeekday + i) % 7],
                    textAlign: TextAlign.center,
                    style: SudokuTokens.caption.copyWith(color: t.inkMuted),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: SudokuTokens.space1),
        for (var week = 0; week < weeks; week++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: switch (week * 7 + i - lead + 1) {
                      final day when day >= 1 && day <= month.daysInMonth =>
                        _day(month.withDay(day)),
                      _ => const SizedBox(height: _Day.minHeight),
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _day(DailyDate date) => _Day(
    key: DailyScreen.dayKey(date),
    date: date,
    done: progress.on(date).length,
    isToday: date == today,
    isSelected: date == selected,
    onTap: date.isOpen(today) ? () => onSelect(date) : null,
  );
}

class _Day extends StatelessWidget {
  const new({
    required this.date,
    required this.done,
    required this.isToday,
    required this.isSelected,
    required this.onTap,
    super.key,
  });

  static const double minHeight = SudokuTokens.minTouch;

  final DailyDate date;

  /// Quantos níveis já foram concluídos.
  final int done;
  final bool isToday;
  final bool isSelected;

  /// `null` num dia que ainda não chegou.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final day = l.dailyDay(date.asDateTime);
    final open = onTap != null;
    return Semantics(
      button: true,
      enabled: open,
      selected: isSelected,
      label: [
        if (isToday) l.dailyToday(day) else day,
        if (done > 0) l.dailyDone(done, Difficulty.values.length),
      ].join(', '),
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(SudokuTokens.radiusMd),
        child: Container(
          constraints: const BoxConstraints(minHeight: minHeight),
          alignment: Alignment.center,
          // A borda, e não só a cor, mostra o dia escolhido.
          decoration: isSelected
              ? BoxDecoration(
                  color: t.surface,
                  border: Border.all(color: t.ink, width: 2),
                  borderRadius: BorderRadius.circular(SudokuTokens.radiusMd),
                )
              : null,
          // Só encolhe se a fonte ampliada não couber num sétimo da tela.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${date.day}',
                  maxLines: 1,
                  softWrap: false,
                  style: SudokuTokens.body.copyWith(
                    color: open ? t.ink : t.inkMuted.withValues(alpha: 0.5),
                    height: 1.25,
                    fontWeight: isToday ? FontWeight.w700 : FontWeight.w400,
                    decoration: isToday ? TextDecoration.underline : null,
                  ),
                ),
                if (done > 0)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.check,
                        size: MediaQuery.textScalerOf(context).scale(11),
                        color: t.ink,
                      ),
                      Text(
                        '$done',
                        style: SudokuTokens.caption.copyWith(
                          color: t.ink,
                          fontSize: 11,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DayLevels extends StatelessWidget {
  const new({required this.date, required this.done, required this.saved});

  final DailyDate date;
  final Set<Difficulty> done;
  final Set<Difficulty> saved;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    return Material(
      color: t.surface,
      borderRadius: BorderRadius.circular(SudokuTokens.radiusLg),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (final level in Difficulty.values) ...[
            if (level != Difficulty.values.first)
              Divider(height: 1, thickness: 1, color: t.lineSoft),
            _LevelRow(
              key: DailyScreen.levelKey(level),
              puzzle: DailyPuzzle(date, level),
              isDone: done.contains(level),
              isSaved: saved.contains(level),
            ),
          ],
        ],
      ),
    );
  }
}

class _LevelRow extends StatelessWidget {
  const new({
    required this.puzzle,
    required this.isDone,
    required this.isSaved,
    super.key,
  });

  final DailyPuzzle puzzle;
  final bool isDone;
  final bool isSaved;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final status = SudokuTokens.body.copyWith(color: t.inkMuted);
    return MergeSemantics(
      child: Semantics(
        button: !isDone,
        child: InkWell(
          onTap: isDone ? null : () => context.go(Routes.dailyGame(puzzle)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  // Com a fonte muito ampliada, o estado desce para a linha de
                  // baixo.
                  Expanded(
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: SudokuTokens.space3,
                      children: [
                        Text(
                          difficultyLabel(context, puzzle.level),
                          style: SudokuTokens.button.copyWith(color: t.ink),
                        ),
                        if (isDone)
                          Text(l.dailyCompleted, style: status)
                        else if (isSaved)
                          Text(l.continueGame, style: status),
                      ],
                    ),
                  ),
                  const SizedBox(width: SudokuTokens.space2),
                  Icon(
                    isDone ? Icons.check : Icons.chevron_right,
                    size: 20,
                    color: isDone ? t.ink : t.inkMuted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
    child: Text(
      text,
      style: SudokuTokens.body.copyWith(color: SudokuTokens.of(context).ink),
    ),
  );
}
