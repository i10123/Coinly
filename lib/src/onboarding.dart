part of '../main.dart';

class LaunchSplashPage extends StatelessWidget {
  const LaunchSplashPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: .97, end: 1),
            duration: _motionDuration(context, _quickMotion),
            curve: _motionCurve,
            builder: (context, scale, child) => Transform.scale(
              scale: scale,
              child: child,
            ),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const _CoinlyMark(size: 88),
              const SizedBox(height: 20),
              const Text('Coinly',
                  style: TextStyle(
                      fontSize: 37,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.15)),
              const SizedBox(height: 5),
              Text('Личный бюджет',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      )),
            ]),
          ),
        ),
      );
}

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({
    super.key,
    required this.language,
    required this.onLanguageChanged,
    required this.onComplete,
  });

  final AppLanguage language;
  final Future<void> Function(AppLanguage language) onLanguageChanged;
  final Future<void> Function(bool startInterfaceTour) onComplete;

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  var _working = false;

  Future<void> _finish(bool startInterfaceTour) async {
    if (_working) return;
    setState(() => _working = true);
    try {
      await widget.onComplete(startInterfaceTour);
    } catch (_) {
      if (mounted) {
        setState(() => _working = false);
        _showNotice(context, 'Не удалось подготовить приложение');
      }
    }
  }

  Future<void> _selectLanguage() async {
    final selected = await _showLanguagePicker(
      context: context,
      title: 'Выберите язык',
      selected: widget.language,
    );
    if (!mounted || selected == null || selected == widget.language) return;
    await widget.onLanguageChanged(selected);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 650;
              return SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                      minHeight: math.max(0, constraints.maxHeight - 40)),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: _OnboardingLanguageButton(
                          language: widget.language,
                          enabled: !_working,
                          onTap: _selectLanguage,
                        ),
                      ),
                      Padding(
                        padding:
                            EdgeInsets.symmetric(vertical: compact ? 12 : 20),
                        child: Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 380),
                            child: _Cover(
                              padding: EdgeInsets.all(compact ? 18 : 26),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  _CoinlyMark(size: compact ? 44 : 62),
                                  SizedBox(height: compact ? 12 : 26),
                                  Text('Coinly',
                                      style: Theme.of(context)
                                          .textTheme
                                          .displayLarge
                                          ?.copyWith(
                                            fontWeight: FontWeight.w800,
                                            color: _ink,
                                            fontSize: compact ? 36 : 52,
                                          )),
                                  SizedBox(height: compact ? 8 : 16),
                                  Text('Как начнём?',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleLarge
                                          ?.copyWith(color: _ink)),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Можно пройти короткое знакомство с интерфейсом на примере. После него все тестовые данные будут удалены.',
                                    style: TextStyle(
                                        color: const Color(0xFFDCE0FA),
                                        fontSize: compact ? 13 : 15,
                                        height: 1.4),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            FilledButton.icon(
                              onPressed: _working ? null : () => _finish(true),
                              icon: _working
                                  ? MediaQuery.disableAnimationsOf(context)
                                      ? const _CoinlyIcon(Icons.hourglass_top_rounded)
                                      : const SizedBox.square(
                                          dimension: 18,
                                          child: CircularProgressIndicator(
                                              strokeWidth: 2))
                                  : const _CoinlyIcon(Icons.explore_rounded),
                              label: const Text('Ознакомиться с интерфейсом',
                                  textAlign: TextAlign.center),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton(
                              onPressed: _working ? null : () => _finish(false),
                              child: const Text('Начать с чистого листа',
                                  textAlign: TextAlign.center),
                            ),
                          ]),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      );
}

class _OnboardingLanguageButton extends StatelessWidget {
  const _OnboardingLanguageButton({
    required this.language,
    required this.enabled,
    required this.onTap,
  });

  final AppLanguage language;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surface,
      shape: _panelShape(context),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onTap : null,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 12, 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              _LanguageFlag(language: language),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Язык',
                        style: TextStyle(
                            fontSize: 11, color: colors.onSurfaceVariant)),
                    Text(
                      language.label,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _CoinlyIcon(Icons.expand_more_rounded,
                  size: 18, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

Future<AppLanguage?> _showLanguagePicker({
  required BuildContext context,
  required String title,
  required AppLanguage selected,
}) =>
    _showCoinlySheet<AppLanguage>(
      context,
      (context) {
        final colors = Theme.of(context).colorScheme;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetHeading(
              title: title,
              icon: Icons.language_rounded,
              onClose: () => Navigator.pop(context),
            ),
            const SizedBox(height: 12),
            for (final language in AppLanguage.values)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Semantics(
                  selected: language == selected,
                  child: _SheetOption(
                    label: Text(language.label),
                    leading: _LanguageFlag(language: language),
                    icon: Icons.language_rounded,
                    color: colors.primary,
                    trailing: language == selected
                        ? _CoinlyIcon(Icons.check_circle_rounded,
                            color: colors.primary)
                        : const SizedBox.shrink(),
                    onTap: () => Navigator.pop(context, language),
                  ),
                ),
              ),
          ],
        );
      },
    );

class _LanguageFlag extends StatelessWidget {
  const _LanguageFlag({required this.language});

  final AppLanguage language;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SizedBox.square(
          dimension: 38,
          child: Center(
            child: material.Text(
              language.flag,
              textScaler: TextScaler.noScaling,
              style: const TextStyle(fontSize: 24),
            ),
          ),
        ),
      );
}
