import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sudoku/domain/entities/settings.dart';
import 'package:sudoku/l10n/generated/app_localizations.dart';
import 'package:sudoku/presentation/controllers/settings_controller.dart';
import 'package:sudoku/presentation/di.dart';
import 'package:sudoku/presentation/theme/sudoku_tokens.dart';
import 'package:sudoku/presentation/widgets/buttons.dart';

/// Configurações: idioma, tema, destaques, cronômetro, teclado, vibração, som
/// e licenças.
class SettingsScreen extends ConsumerWidget {
  const new({super.key});

  static Key switchKey(String name) => Key('switch-$name');
  static Key themeKey(AppTheme theme) => Key('theme-${theme.name}');
  static const languageKey = Key('settings-language');
  static const licensesKey = Key('settings-licenses');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(settingsControllerProvider);
    final controller = ref.read(settingsControllerProvider.notifier);
    void set(Settings Function(Settings) change) => controller.update(change);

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
              title: Text(l.settings),
            ),
            const SizedBox(height: 20),
            _Group(
              title: l.general,
              children: [
                _Row(
                  key: languageKey,
                  label: l.language,
                  onTap: () => _pickLanguage(context, ref, s.language),
                  trailing: _Value(text: _languageName(l, s.language)),
                ),
                _ThemeRow(
                  value: s.theme,
                  onChanged: (v) => set((x) => x.copyWith(theme: v)),
                ),
                // Só no Android 12 ou mais novo, que informa a cor.
                if (ref.watch(wallpaperColorProvider) != null)
                  _SwitchRow(
                    name: 'dynamicColors',
                    label: l.dynamicColors,
                    value: s.dynamicColors,
                    onChanged: (v) => set((x) => x.copyWith(dynamicColors: v)),
                  ),
              ],
            ),
            const SizedBox(height: 20),
            _Group(
              title: l.game,
              children: [
                _SwitchRow(
                  name: 'highlightErrors',
                  label: l.highlightErrors,
                  value: s.highlightErrors,
                  onChanged: (v) => set((x) => x.copyWith(highlightErrors: v)),
                ),
                _SwitchRow(
                  name: 'highlightConflicts',
                  label: l.highlightConflicts,
                  value: s.highlightConflicts,
                  onChanged: (v) =>
                      set((x) => x.copyWith(highlightConflicts: v)),
                ),
                _SwitchRow(
                  name: 'highlightSameNumbers',
                  label: l.highlightSameNumbers,
                  value: s.highlightSameNumbers,
                  onChanged: (v) =>
                      set((x) => x.copyWith(highlightSameNumbers: v)),
                ),
                _SwitchRow(
                  name: 'highlightUnits',
                  label: l.highlightUnits,
                  value: s.highlightUnits,
                  onChanged: (v) => set((x) => x.copyWith(highlightUnits: v)),
                ),
                _SwitchRow(
                  name: 'showTimer',
                  label: l.showTimer,
                  value: s.showTimer,
                  onChanged: (v) => set((x) => x.copyWith(showTimer: v)),
                ),
                _SwitchRow(
                  name: 'hideCompletedNumbers',
                  label: l.hideCompletedNumbers,
                  value: s.hideCompletedNumbers,
                  onChanged: (v) =>
                      set((x) => x.copyWith(hideCompletedNumbers: v)),
                ),
                _SwitchRow(
                  name: 'numberFirst',
                  label: l.numberFirst,
                  value: s.numberFirst,
                  onChanged: (v) => set((x) => x.copyWith(numberFirst: v)),
                ),
                _SwitchRow(
                  name: 'explainHints',
                  label: l.explainHints,
                  value: s.explainHints,
                  onChanged: (v) => set((x) => x.copyWith(explainHints: v)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _Group(
              title: l.feedback,
              children: [
                _SwitchRow(
                  name: 'vibration',
                  label: l.vibration,
                  value: s.vibration,
                  onChanged: (v) => set((x) => x.copyWith(vibration: v)),
                ),
                _SwitchRow(
                  name: 'sound',
                  label: l.sound,
                  value: s.sound,
                  onChanged: (v) => set((x) => x.copyWith(sound: v)),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _Group(
              title: l.about,
              children: [
                _Row(
                  key: licensesKey,
                  label: l.licenses,
                  // A lista vem pronta do Flutter, com a licença de cada
                  // biblioteca do pacote.
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: l.appTitle,
                    applicationLegalese: '© 2026 Rafael Vieira',
                  ),
                  trailing: const _Value(text: ''),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _languageName(AppLocalizations l, AppLanguage lang) =>
      switch (lang) {
        AppLanguage.system => l.languageSystem,
        AppLanguage.portugueseBrazil => l.languagePortuguese,
        AppLanguage.english => l.languageEnglish,
      };

  Future<void> _pickLanguage(
    BuildContext context,
    WidgetRef ref,
    AppLanguage current,
  ) async {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    final chosen = await showDialog<AppLanguage>(
      context: context,
      builder: (context) => SimpleDialog(
        backgroundColor: t.surface,
        title: Text(
          l.language,
          style: SudokuTokens.title.copyWith(color: t.ink),
        ),
        children: [
          RadioGroup<AppLanguage>(
            groupValue: current,
            onChanged: (v) => Navigator.of(context).pop(v),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final lang in AppLanguage.values)
                  RadioListTile<AppLanguage>(
                    key: Key('language-${lang.name}'),
                    value: lang,
                    activeColor: t.ink,
                    title: Text(
                      _languageName(l, lang),
                      style: SudokuTokens.body.copyWith(color: t.ink),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (chosen != null) {
      await ref
          .read(settingsControllerProvider.notifier)
          .update((s) => s.copyWith(language: chosen));
    }
  }
}

class _Group extends StatelessWidget {
  const new({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 6),
          child: Semantics(
            header: true,
            child: Text(
              title,
              style: SudokuTokens.caption.copyWith(color: t.inkMuted),
            ),
          ),
        ),
        Material(
          color: t.surface,
          borderRadius: BorderRadius.circular(SudokuTokens.radiusLg),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) Divider(height: 1, thickness: 1, color: t.lineSoft),
                children[i],
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const new({
    required this.label,
    required this.trailing,
    this.onTap,
    super.key,
  });

  final String label;
  final Widget trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: SudokuTokens.body.copyWith(color: t.ink),
                ),
              ),
              const SizedBox(width: SudokuTokens.space4),
              // Largura máxima em vez de Flexible: com Flexible o rótulo e o
              // controle dividiam a linha ao meio e o switch ia para o centro
              // (DS-01).
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 180),
                child: trailing,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Value extends StatelessWidget {
  const new({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final t = SudokuTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: SudokuTokens.body.copyWith(fontSize: 15, color: t.inkMuted),
          ),
        ),
        const SizedBox(width: SudokuTokens.space1),
        Icon(Icons.chevron_right, size: 20, color: t.inkMuted),
      ],
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const new({
    required this.name,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final String name;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: _Row(
        label: label,
        onTap: () => onChanged(!value),
        trailing: Switch(
          key: SettingsScreen.switchKey(name),
          value: value,
          onChanged: onChanged,
        ),
      ),
    );
  }
}

/// Tema: controle segmentado Claro / Escuro / Sistema.
class _ThemeRow extends StatelessWidget {
  const new({required this.value, required this.onChanged});

  final AppTheme value;
  final ValueChanged<AppTheme> onChanged;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final t = SudokuTokens.of(context);
    String label(AppTheme v) => switch (v) {
      AppTheme.light => l.themeLight,
      AppTheme.dark => l.themeDark,
      AppTheme.system => l.themeSystem,
    };
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l.theme, style: SudokuTokens.body.copyWith(color: t.ink)),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: t.surfaceRaised,
              borderRadius: BorderRadius.circular(SudokuTokens.radiusMd),
            ),
            child: Row(
              children: [
                for (final option in AppTheme.values)
                  Expanded(
                    child: Semantics(
                      button: true,
                      inMutuallyExclusiveGroup: true,
                      checked: option == value,
                      child: Material(
                        color: option == value ? t.ink : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          key: SettingsScreen.themeKey(option),
                          onTap: () => onChanged(option),
                          child: SizedBox(
                            height: SudokuTokens.minTouch,
                            child: Center(
                              child: Text(
                                label(option),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: option == value
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: option == value ? t.surface : t.ink,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
