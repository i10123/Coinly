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
              const ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(32)),
                child: Image(
                  image: AssetImage('assets/images/coinly_logo.jpg'),
                  width: 92,
                  height: 92,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(height: 16),
              const Text('Coinly',
                  style: TextStyle(
                      fontSize: 29,
                      fontWeight: FontWeight.w600,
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
    final selected = await showDialog<AppLanguage>(
      context: context,
      animationStyle: MediaQuery.disableAnimationsOf(context)
          ? AnimationStyle.noAnimation
          : null,
      builder: (context) => _LanguagePickerDialog(
        title: 'Выберите язык',
        selected: widget.language,
      ),
    );
    if (!mounted || selected == null || selected == widget.language) return;
    await widget.onLanguageChanged(selected);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                    minHeight: math.max(0, constraints.maxHeight - 28)),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _OnboardingLanguageButton(
                        language: widget.language,
                        enabled: !_working,
                        onTap: _selectLanguage,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 20),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 380),
                          child: _SummaryCard(
                            accent: _amber,
                            child: Column(
                              children: [
                                const _OptionIcon(
                                    icon: Icons.explore_rounded, color: _amber),
                                const SizedBox(height: 14),
                                Text('Как начнём?',
                                    textAlign: TextAlign.center,
                                    style: Theme.of(context)
                                        .textTheme
                                        .headlineSmall
                                        ?.copyWith(
                                            fontWeight: FontWeight.w800)),
                                const SizedBox(height: 8),
                                Text(
                                  'Можно пройти короткое знакомство с интерфейсом на примере. После него все тестовые данные будут удалены.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                      color: Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant,
                                      height: 1.45),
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
                                    ? const Icon(Icons.hourglass_top_rounded)
                                    : const SizedBox.square(
                                        dimension: 18,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2))
                                : const Icon(Icons.explore_rounded),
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
            ),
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
              _OptionIcon(icon: Icons.language_rounded, color: colors.primary),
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
              Icon(Icons.expand_more_rounded,
                  size: 18, color: colors.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _LanguagePickerDialog extends StatelessWidget {
  const _LanguagePickerDialog({
    required this.title,
    required this.selected,
  });

  final String title;
  final AppLanguage selected;

  @override
  Widget build(BuildContext context) => Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: _panelShape(context, radius: 22),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                  child: _SheetOption(
                    label: Text(language.label),
                    icon: Icons.language_rounded,
                    color: Theme.of(context).colorScheme.primary,
                    trailing: language == selected
                        ? Icon(
                            Icons.check_circle_rounded,
                            color: Theme.of(context).colorScheme.primary,
                          )
                        : const SizedBox.shrink(),
                    onTap: () => Navigator.pop(context, language),
                  ),
                ),
            ],
          ),
        ),
      );
}
