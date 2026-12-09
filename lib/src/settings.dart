part of '../main.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({
    super.key,
    required this.hasPin,
    required this.biometricsEnabled,
    required this.onSetPin,
    required this.onVerifyPin,
    required this.onPinLockRemaining,
    required this.onRemovePin,
    required this.onEnableBiometrics,
    required this.onSetBiometricsEnabled,
    required this.lockDelay,
    required this.onLockDelayChanged,
    required this.onExportData,
    required this.onShareTransactions,
    required this.onImportData,
    required this.currency,
    required this.onCurrencyChanged,
    required this.language,
    required this.onLanguageChanged,
    required this.onClearData,
    this.onThemeChanged,
    this.widgetAmountsHidden = false,
    this.onWidgetAmountsHiddenChanged,
    this.reminderEnabled = false,
    this.reminderMinutes = _defaultReminderMinutes,
    this.onReminderChanged,
  });

  final bool reminderEnabled;
  final int reminderMinutes;

  /// Returns false when notifications are not allowed.
  final Future<bool> Function(bool enabled, int minutes)? onReminderChanged;
  final bool widgetAmountsHidden;
  final Future<void> Function(bool hidden)? onWidgetAmountsHiddenChanged;
  final bool hasPin;
  final bool biometricsEnabled;
  final Future<void> Function(String pin) onSetPin;
  final Future<bool> Function(String pin) onVerifyPin;
  final Future<Duration?> Function() onPinLockRemaining;
  final Future<void> Function() onRemovePin;
  final Future<bool> Function() onEnableBiometrics;
  final Future<void> Function(bool enabled) onSetBiometricsEnabled;
  final Duration lockDelay;
  final Future<void> Function(Duration delay) onLockDelayChanged;
  final Future<void> Function() onExportData;
  final Future<void> Function() onShareTransactions;
  final Future<void> Function() onImportData;
  final String currency;
  final Future<void> Function(String currency) onCurrencyChanged;
  final AppLanguage language;
  final Future<void> Function(AppLanguage language) onLanguageChanged;
  final Future<void> Function() onClearData;
  final VoidCallback? onThemeChanged;

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late bool _hasPin;
  late bool _biometricsEnabled;
  bool _biometricsAvailable = false;
  bool _checkingBiometrics = true;
  bool _handlingBackup = false;
  late String _currency;
  late AppLanguage _language;
  late Duration _lockDelay;
  late bool _widgetAmountsHidden;
  late bool _reminderEnabled;
  late int _reminderMinutes;

  Future<void> _changeReminder(bool enabled, int minutes) async {
    final applied = await widget.onReminderChanged?.call(enabled, minutes);
    if (!mounted) return;
    if (applied == true) {
      setState(() {
        _reminderEnabled = enabled;
        _reminderMinutes = minutes;
      });
    } else if (enabled) {
      _showNotice(
          context, 'Разрешите уведомления для Coinly в настройках телефона');
    }
  }

  Future<void> _selectReminderTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
          hour: _reminderMinutes ~/ 60, minute: _reminderMinutes % 60),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (selected == null) return;
    await _changeReminder(true, selected.hour * 60 + selected.minute);
  }

  @override
  void initState() {
    super.initState();
    _widgetAmountsHidden = widget.widgetAmountsHidden;
    _reminderEnabled = widget.reminderEnabled;
    _reminderMinutes = widget.reminderMinutes;
    _hasPin = widget.hasPin;
    _biometricsEnabled = widget.biometricsEnabled;
    _currency = widget.currency;
    _language = widget.language;
    _lockDelay = widget.lockDelay;
    if (_hasPin) {
      _checkBiometrics();
    } else {
      _checkingBiometrics = false;
    }
  }

  Future<void> _checkBiometrics() async {
    final auth = LocalAuthentication();
    try {
      final supported = await auth.isDeviceSupported();
      final available = await auth.getAvailableBiometrics();
      if (mounted) {
        setState(() {
          _biometricsAvailable = supported && available.isNotEmpty;
          _checkingBiometrics = false;
        });
      }
    } on LocalAuthException {
      if (mounted) setState(() => _checkingBiometrics = false);
    }
  }

  Future<void> _managePin() async {
    final changed = await Navigator.of(context).push<bool>(
      AppPageRoute(
        builder: (_) => PinChangePage(
          hasExistingPin: _hasPin,
          onVerifyOldPin: widget.onVerifyPin,
          onLockRemaining: widget.onPinLockRemaining,
          onSavePin: widget.onSetPin,
        ),
      ),
    );
    if (changed == true && mounted) {
      setState(() => _hasPin = true);
      _checkBiometrics();
    }
  }

  Future<void> _removePin() async {
    final removed = await Navigator.of(context).push<bool>(
      AppPageRoute(
        builder: (_) => PinRemovalPage(
          onVerifyPin: widget.onVerifyPin,
          onLockRemaining: widget.onPinLockRemaining,
          onRemovePin: widget.onRemovePin,
        ),
      ),
    );
    if (removed == true && mounted) {
      setState(() {
        _hasPin = false;
        _biometricsEnabled = false;
      });
    }
  }

  Future<void> _toggleBiometrics(bool value) async {
    if (value) {
      if (!_hasPin) {
        _showNotice(context, 'Сначала установите PIN-код');
        return;
      }
      if (!_biometricsAvailable) {
        _showNotice(context, 'На устройстве не настроена биометрия');
        return;
      }
      final enabled = await widget.onEnableBiometrics();
      if (!mounted) return;
      if (enabled) {
        setState(() => _biometricsEnabled = true);
      } else {
        _showNotice(context, 'Не удалось подтвердить биометрию');
      }
      return;
    }
    await widget.onSetBiometricsEnabled(false);
    if (mounted) setState(() => _biometricsEnabled = false);
  }

  Future<void> _handleBackup(Future<void> Function() action) async {
    if (_handlingBackup) return;
    setState(() => _handlingBackup = true);
    try {
      await action();
    } finally {
      if (mounted) setState(() => _handlingBackup = false);
    }
  }

  Future<void> _selectCurrency() async {
    final selected = await _showCoinlySheet<String>(
      context,
      (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(
            title: 'Основная валюта',
            icon: Icons.currency_exchange_rounded,
            onClose: () => Navigator.pop(context),
          ),
          const SizedBox(height: 8),
          Text(
            'Смена валюты не конвертирует уже введённые суммы.',
            style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 12),
          for (final currency in _supportedCurrencies)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SheetOption(
                icon: Icons.currency_exchange_rounded,
                color: _iris,
                label: Text(currency),
                trailing: _selectionMark(context, currency == _currency),
                onTap: () => Navigator.pop(context, currency),
              ),
            ),
        ],
      ),
    );
    if (!mounted || selected == null || selected == _currency) return;
    setState(() => _currency = selected);
    await widget.onCurrencyChanged(selected);
  }

  Future<void> _selectLanguage() async {
    final selected = await _showLanguagePicker(
      context: context,
      title: 'Язык интерфейса',
      selected: _language,
    );
    if (!mounted || selected == null || selected == _language) return;
    setState(() => _language = selected);
    await widget.onLanguageChanged(selected);
  }

  Future<void> _selectLockDelay() async {
    final selected = await _showCoinlySheet<Duration>(
      context,
      (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(
            title: 'Блокировать после выхода',
            icon: Icons.timer_outlined,
            onClose: () => Navigator.pop(context),
          ),
          const SizedBox(height: 14),
          for (final delay in _lockDelayOptions)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SheetOption(
                icon: Icons.schedule_rounded,
                color: _iris,
                label: Text(_lockDelayLabel(delay)),
                trailing: _selectionMark(context, delay == _lockDelay),
                onTap: () => Navigator.pop(context, delay),
              ),
            ),
        ],
      ),
    );
    if (!mounted || selected == null || selected == _lockDelay) return;
    await widget.onLockDelayChanged(selected);
    if (mounted) setState(() => _lockDelay = selected);
  }

  Widget _selectionMark(BuildContext context, bool selected) => selected
      ? Icon(Icons.check_circle_rounded,
          color: Theme.of(context).colorScheme.primary)
      : const SizedBox.shrink();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.colorScheme.onSurfaceVariant;
    final labelStyle = theme.textTheme.titleSmall?.copyWith(
      color: secondary,
      fontWeight: FontWeight.w800,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Настройки')),
      body: SafeArea(
        top: false,
        child: PageFrame(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (widget.onThemeChanged != null) ...[
                Text('Оформление', style: labelStyle),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _ThemeChoice(
                        dark: false,
                        selected: theme.brightness == Brightness.light,
                        onTap: widget.onThemeChanged!,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _ThemeChoice(
                        dark: true,
                        selected: theme.brightness == Brightness.dark,
                        onTap: widget.onThemeChanged!,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
              ],
              Text('Безопасность', style: labelStyle),
              const SizedBox(height: 10),
              _SettingsGroup(children: [
                _SettingsRow(
                  icon: Icons.password_rounded,
                  color: _iris,
                  title: _hasPin ? 'Изменить PIN-код' : 'Установить PIN-код',
                  subtitle: _hasPin
                      ? 'Код состоит из 4 цифр'
                      : 'Защита входа не включена',
                  onTap: _managePin,
                ),
                if (_hasPin) ...[
                  _SettingsRow(
                    icon: Icons.lock_open_rounded,
                    color: _coral,
                    title: 'Отключить PIN-код',
                    subtitle: 'Потребуется текущий PIN-код',
                    onTap: _removePin,
                  ),
                ],
                _SettingsSwitchRow(
                  icon: Icons.fingerprint_rounded,
                  color: _hasPin ? _mint : secondary,
                  title: 'Вход по биометрии',
                  subtitle: !_hasPin
                      ? 'Установите PIN-код, чтобы включить'
                      : _checkingBiometrics
                          ? 'Проверяем доступность…'
                          : _biometricsAvailable
                              ? 'Использует способ, настроенный на устройстве'
                              : 'Не настроена на этом устройстве',
                  value: _hasPin && _biometricsEnabled,
                  onChanged: _hasPin && !_checkingBiometrics
                      ? _toggleBiometrics
                      : null,
                ),
                if (_hasPin) ...[
                  Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    child: Text(
                      'Если биометрия недоступна, для входа используется PIN.',
                      style:
                          theme.textTheme.bodySmall?.copyWith(color: secondary),
                    ),
                  ),
                  _SettingsRow(
                    icon: Icons.timer_outlined,
                    color: theme.colorScheme.tertiary,
                    title: 'Блокировать после выхода',
                    subtitle: _lockDelayLabel(_lockDelay),
                    onTap: _selectLockDelay,
                  ),
                ],
              ]),
              if (_homeWidgetsSupported) ...[
                const SizedBox(height: 24),
                Text('Виджеты и напоминания', style: labelStyle),
                const SizedBox(height: 10),
                _SettingsGroup(children: [
                  _SettingsSwitchRow(
                    icon: Icons.widgets_outlined,
                    color: _mint,
                    title: 'Скрывать суммы на виджетах',
                    subtitle: 'Виджеты видны без PIN-кода',
                    value: _widgetAmountsHidden,
                    onChanged: (value) async {
                      setState(() => _widgetAmountsHidden = value);
                      await widget.onWidgetAmountsHiddenChanged?.call(value);
                    },
                  ),
                  _SettingsSwitchRow(
                    icon: Icons.notifications_none_rounded,
                    color: _iris,
                    title: 'Напоминание вечером',
                    subtitle: 'Если за день нет ни одной операции',
                    value: _reminderEnabled,
                    onChanged: (value) =>
                        _changeReminder(value, _reminderMinutes),
                  ),
                  if (_reminderEnabled) ...[
                    _SettingsRow(
                      icon: Icons.schedule_rounded,
                      color: _iris,
                      title: 'Время напоминания',
                      subtitle: reminderTimeLabel(_reminderMinutes),
                      onTap: _selectReminderTime,
                    ),
                  ],
                ]),
              ],
              const SizedBox(height: 24),
              Text('Данные', style: labelStyle),
              const SizedBox(height: 10),
              _SettingsGroup(children: [
                _SettingsRow(
                  icon: Icons.currency_exchange_rounded,
                  color: theme.colorScheme.tertiary,
                  title: 'Основная валюта',
                  subtitle: _currency,
                  onTap: _selectCurrency,
                ),
                _SettingsRow(
                  icon: Icons.language_rounded,
                  color: theme.colorScheme.tertiary,
                  title: 'Язык интерфейса',
                  subtitle: _language.label,
                  onTap: _selectLanguage,
                ),
                _SettingsRow(
                  icon: Icons.file_upload_outlined,
                  color: _mint,
                  title: 'Экспортировать данные',
                  subtitle: 'Сохранить данные, карты и настройки под паролем',
                  onTap: _handlingBackup
                      ? null
                      : () => _handleBackup(widget.onExportData),
                ),
                _SettingsRow(
                  icon: Icons.share_rounded,
                  color: theme.colorScheme.tertiary,
                  title: 'Поделиться операциями',
                  subtitle: 'CSV, TXT или Markdown',
                  onTap: _handlingBackup
                      ? null
                      : () => _handleBackup(widget.onShareTransactions),
                ),
                _SettingsRow(
                  icon: Icons.file_download_outlined,
                  color: _iris,
                  title: 'Импортировать данные',
                  subtitle: 'Выбрать резервную копию Coinly (.json)',
                  onTap: _handlingBackup
                      ? null
                      : () => _handleBackup(widget.onImportData),
                ),
              ]),
              const SizedBox(height: 16),
              _SettingsGroup(children: [
                _SettingsRow(
                  icon: Icons.delete_forever_outlined,
                  color: _coral,
                  title: 'Очистить данные приложения',
                  subtitle: 'Рекомендуем сначала экспортировать данные',
                  onTap: widget.onClearData,
                ),
              ]),
              const SizedBox(height: 22),
              //noinspection SpellCheckingInspection
              Center(
                child: Text(
                  'создано nifranchin',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall?.copyWith(color: secondary),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ThemeChoice extends StatelessWidget {
  const _ThemeChoice({
    required this.dark,
    required this.selected,
    required this.onTap,
  });

  final bool dark, selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final preview = dark ? _surface : const Color(0xFFF2F3F9);
    final border = _panelShape(context).copyWith(
      side:
          BorderSide(color: selected ? colors.primary : colors.outlineVariant),
    );
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: colors.surface,
        shape: border,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: selected ? null : onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  height: 55,
                  width: double.infinity,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: preview,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Icon(
                      dark
                          ? Icons.dark_mode_outlined
                          : Icons.light_mode_outlined,
                      color: dark ? _iris : const Color(0xFF434BC4),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: Text(
                      dark ? 'Тёмная тема' : 'Светлая тема',
                      style: theme.textTheme.labelLarge,
                    ),
                  ),
                  if (selected)
                    Icon(Icons.check_circle_rounded,
                        color: colors.primary, size: 17),
                ]),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => _Card(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0)
                const Divider(height: 1, indent: 64, endIndent: 14),
              child,
            ],
          ],
        ),
      );
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SwitchListTile.adaptive(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      secondary: _OptionIcon(icon: icon, color: color),
      title: Text(title,
          style: theme.textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w800)),
      subtitle: Text(subtitle,
          style: theme.textTheme.bodySmall
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
      value: value,
      onChanged: onChanged,
    );
  }
}

class _SettingsRow extends StatelessWidget {
  const _SettingsRow({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      onTap: onTap,
      leading: _OptionIcon(icon: icon, color: color),
      title: Text(
        title,
        style:
            theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w800),
      ),
      subtitle: Text(
        subtitle,
        style:
            theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: onTap == null ? theme.disabledColor : colors.onSurfaceVariant,
      ),
    );
  }
}

String _pinLockMessage(Duration remaining) {
  final seconds = remaining.inSeconds + 1;
  return _appLanguage == AppLanguage.english
      ? 'Too many attempts. Try again in $seconds sec.'
      : 'Слишком много попыток. Повторите через $seconds сек.';
}

mixin _PinLockTimer<T extends StatefulWidget> on State<T> {
  Timer? _pinLockTimer;
  Duration? _lockedFor;
  bool _refreshingPinLock = false;

  Future<Duration?> readPinLockRemaining();
  void onPinLockStateChanged(Duration? remaining);

  bool get pinInputLocked => _lockedFor != null;
  String? get pinLockMessage =>
      _lockedFor == null ? null : _pinLockMessage(_lockedFor!);

  void initializePinLockTimer() {
    unawaited(refreshPinLock());
  }

  Future<void> refreshPinLock() async {
    if (_refreshingPinLock) return;
    _refreshingPinLock = true;
    Duration? remaining;
    try {
      remaining = await readPinLockRemaining();
    } finally {
      _refreshingPinLock = false;
    }
    if (!mounted) return;

    final wasLocked = _lockedFor != null;
    if (remaining == null) {
      _pinLockTimer?.cancel();
      _pinLockTimer = null;
    } else {
      _pinLockTimer ??= Timer.periodic(
        const Duration(seconds: 1),
        (_) => unawaited(refreshPinLock()),
      );
    }
    if (!wasLocked && remaining != null) onPinLockStateChanged(remaining);
    setState(() => _lockedFor = remaining);
  }

  void disposePinLockTimer() {
    _pinLockTimer?.cancel();
  }
}

class PinChangePage extends StatefulWidget {
  const PinChangePage({
    super.key,
    required this.hasExistingPin,
    required this.onVerifyOldPin,
    required this.onLockRemaining,
    required this.onSavePin,
  });

  final bool hasExistingPin;
  final Future<bool> Function(String pin) onVerifyOldPin;
  final Future<Duration?> Function() onLockRemaining;
  final Future<void> Function(String pin) onSavePin;

  @override
  State<PinChangePage> createState() => _PinChangePageState();
}

class _PinChangePageState extends State<PinChangePage>
    with _PinLockTimer<PinChangePage> {
  final _controller = TextEditingController();
  late int _step;
  String? _newPin;
  String? _error;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _step = widget.hasExistingPin ? 0 : 1;
    if (widget.hasExistingPin) initializePinLockTimer();
  }

  @override
  void dispose() {
    disposePinLockTimer();
    _controller.dispose();
    super.dispose();
  }

  @override
  Future<Duration?> readPinLockRemaining() => widget.onLockRemaining();

  @override
  void onPinLockStateChanged(Duration? remaining) {
    if (remaining != null) {
      _controller.clear();
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _submit() async {
    if (_working || (_step == 0 && pinInputLocked)) return;
    final pin = _controller.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() => _error = 'PIN должен содержать 4 цифры');
      return;
    }
    if (_step == 0) {
      setState(() {
        _working = true;
        _error = null;
      });
      final valid = await widget.onVerifyOldPin(pin);
      if (!mounted) return;
      if (!valid) {
        await refreshPinLock();
        if (!mounted) return;
        setState(() {
          _working = false;
          _error = pinInputLocked ? null : 'Старый PIN введён неверно';
          _controller.clear();
        });
        return;
      }
      setState(() {
        _working = false;
        _step = 1;
        _controller.clear();
      });
      return;
    }
    if (_step == 1) {
      setState(() {
        _newPin = pin;
        _step = 2;
        _error = null;
        _controller.clear();
      });
      return;
    }
    if (pin != _newPin) {
      setState(() {
        _error = 'Новые PIN-коды не совпадают';
        _controller.clear();
      });
      return;
    }
    setState(() {
      _working = true;
      _error = null;
    });
    await widget.onSavePin(pin);
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_step) {
      0 => 'Введите старый PIN',
      1 => widget.hasExistingPin ? 'Введите новый PIN' : 'Создайте PIN-код',
      _ => 'Повторите новый PIN',
    };
    final subtitle = switch (_step) {
      0 => 'Это подтвердит изменение кода',
      1 => 'Ровно 4 цифры',
      _ => 'Введите PIN ещё раз',
    };
    return Scaffold(
      appBar: AppBar(),
      body: _PinPanel(
        icon: Icons.password_rounded,
        accent: _iris,
        title: title,
        subtitle: subtitle,
        children: [
          PinCellsField(
            controller: _controller,
            onSubmitted: (_) => _submit(),
            onChanged: (pin) {
              if (_error != null) setState(() => _error = null);
              if (pin.length == 4) _submit();
            },
            errorText: _step == 0 ? pinLockMessage ?? _error : _error,
            enabled: !_working && !(_step == 0 && pinInputLocked),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed:
                  _working || (_step == 0 && pinInputLocked) ? null : _submit,
              child: Text(_working ? 'Сохраняем…' : 'Продолжить'),
            ),
          ),
        ],
      ),
    );
  }
}

class PinRemovalPage extends StatefulWidget {
  const PinRemovalPage({
    super.key,
    required this.onVerifyPin,
    required this.onLockRemaining,
    required this.onRemovePin,
  });

  final Future<bool> Function(String pin) onVerifyPin;
  final Future<Duration?> Function() onLockRemaining;
  final Future<void> Function() onRemovePin;

  @override
  State<PinRemovalPage> createState() => _PinRemovalPageState();
}

class _PinRemovalPageState extends State<PinRemovalPage>
    with _PinLockTimer<PinRemovalPage> {
  final _controller = TextEditingController();
  String? _error;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    initializePinLockTimer();
  }

  @override
  void dispose() {
    disposePinLockTimer();
    _controller.dispose();
    super.dispose();
  }

  @override
  Future<Duration?> readPinLockRemaining() => widget.onLockRemaining();

  @override
  void onPinLockStateChanged(Duration? remaining) {
    if (remaining != null) {
      _controller.clear();
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _submit() async {
    if (_working || pinInputLocked) return;
    final pin = _controller.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() => _error = 'Введите текущий PIN из 4 цифр');
      return;
    }
    setState(() {
      _working = true;
      _error = null;
    });
    final valid = await widget.onVerifyPin(pin);
    if (!mounted) return;
    if (!valid) {
      await refreshPinLock();
      if (!mounted) return;
      setState(() {
        _working = false;
        _error = pinInputLocked ? null : 'PIN-код введён неверно';
        _controller.clear();
      });
      return;
    }
    await widget.onRemovePin();
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          leading: IconButton(
            tooltip: MaterialLocalizations.of(context).backButtonTooltip,
            onPressed: _working ? null : () => Navigator.pop(context),
            icon: const BackButtonIcon(),
          ),
        ),
        body: _PinPanel(
          icon: Icons.lock_open_rounded,
          accent: _coral,
          title: 'Отключить PIN-код',
          subtitle: 'Введите текущий PIN для подтверждения',
          children: [
            PinCellsField(
              controller: _controller,
              onSubmitted: (_) => _submit(),
              onChanged: (pin) {
                if (_error != null) setState(() => _error = null);
                if (pin.length == 4) _submit();
              },
              errorText: pinLockMessage ?? _error,
              enabled: !_working && !pinInputLocked,
            ),
            if (_working) ...[
              const SizedBox(height: 20),
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: _coral,
                ),
              ),
            ],
          ],
        ),
      );
}

class _PinPanel extends StatelessWidget {
  const _PinPanel({
    required this.icon,
    required this.accent,
    required this.title,
    required this.subtitle,
    required this.children,
  });

  final IconData icon;
  final Color accent;
  final String title;
  final String subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: _Card(
              padding: EdgeInsets.zero,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Cover(
                    child: Column(
                      children: [
                        Icon(icon, color: accent, size: 30),
                        const SizedBox(height: 12),
                        Text(title,
                            style: theme.textTheme.headlineSmall
                                ?.copyWith(color: _ink),
                            textAlign: TextAlign.center),
                        const SizedBox(height: 6),
                        Text(subtitle,
                            style: const TextStyle(color: Color(0xFFDCE0FA)),
                            textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: children,
                    ),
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

class PinCellsField extends StatefulWidget {
  const PinCellsField({
    super.key,
    required this.controller,
    required this.onSubmitted,
    this.onChanged,
    this.errorText,
    this.enabled = true,
  });

  final TextEditingController controller;
  final ValueChanged<String> onSubmitted;
  final ValueChanged<String>? onChanged;
  final String? errorText;
  final bool enabled;

  @override
  State<PinCellsField> createState() => _PinCellsFieldState();
}

class _PinCellsFieldState extends State<PinCellsField> {
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refresh);
    _focusNode.addListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.enabled) _focusNode.requestFocus();
    });
  }

  @override
  void didUpdateWidget(covariant PinCellsField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_refresh);
      widget.controller.addListener(_refresh);
    }
    if (!oldWidget.enabled && widget.enabled) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refresh);
    _focusNode.removeListener(_refresh);
    _focusNode.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = colors.primary;
    final entered = widget.controller.text.length;
    final hasError = widget.errorText != null;
    final focused = _focusNode.hasFocus;
    final duration = _motionDuration(context, _quickMotion);
    final filledSurface =
        Color.alphaBlend(accent.withValues(alpha: .10), colors.surface);
    return Column(children: [
      ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 262, minHeight: 62),
        child: Stack(children: [
          ExcludeSemantics(
            child: IgnorePointer(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(4, (index) {
                  final isFilled = index < entered;
                  final isCurrent = focused && index == entered && entered < 4;
                  final border = hasError
                      ? colors.error
                      : isCurrent
                          ? accent
                          : colors.outlineVariant;
                  return Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(right: index == 3 ? 0 : 8),
                      child: TweenAnimationBuilder<Decoration>(
                        duration: duration,
                        curve: _motionCurve,
                        tween: DecorationTween(
                          end: BoxDecoration(
                            color: isFilled ? filledSurface : colors.surface,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: border,
                              width: isCurrent || hasError ? 1.5 : 1,
                            ),
                          ),
                        ),
                        builder: (context, decoration, child) => DecoratedBox(
                          decoration: decoration,
                          child: child,
                        ),
                        child: SizedBox(
                          height: 62,
                          child: Center(
                            child: isFilled
                                ? Icon(Icons.circle,
                                    size: 10, color: colors.onSurface)
                                : null,
                          ),
                        ),
                      ),
                    ),
                  );
                }),
              ),
            ),
          ),
          // A full-size transparent native field makes the Android keyboard
          // appear reliably while no PIN digit or cursor is ever visible.
          Positioned.fill(
            child: Semantics(
              label: _tr('PIN-код, 4 цифры'),
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                enabled: widget.enabled,
                autofocus: true,
                maxLength: 4,
                obscureText: true,
                enableInteractiveSelection: false,
                enableIMEPersonalizedLearning: false,
                enableSuggestions: false,
                autocorrect: false,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                onChanged: widget.onChanged,
                onSubmitted: widget.onSubmitted,
                showCursor: false,
                style: const TextStyle(color: Colors.transparent),
                cursorColor: Colors.transparent,
                selectionControls: null,
                decoration: const InputDecoration(
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  counterText: '',
                  filled: false,
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                ),
              ),
            ),
          ),
        ]),
      ),
      if (hasError) ...[
        const SizedBox(height: 10),
        Semantics(
          liveRegion: true,
          child: Text(
            widget.errorText!,
            textAlign: TextAlign.center,
            style: TextStyle(color: colors.error, fontSize: 12),
          ),
        ),
      ],
    ]);
  }
}

class PinGate extends StatefulWidget {
  const PinGate({
    super.key,
    required this.hasPin,
    required this.onSetPin,
    required this.onUnlock,
    required this.biometricsEnabled,
    required this.onBiometricUnlock,
    required this.onLockRemaining,
  });

  final bool hasPin;
  final Future<void> Function(String pin) onSetPin;
  final Future<bool> Function(String pin) onUnlock;
  final bool biometricsEnabled;
  final Future<bool> Function() onBiometricUnlock;
  final Future<Duration?> Function() onLockRemaining;

  @override
  State<PinGate> createState() => _PinGateState();
}

class _PinGateState extends State<PinGate> with _PinLockTimer<PinGate> {
  final _controller = TextEditingController();
  String? _firstPin;
  String? _error;
  bool _working = false;
  bool _biometricWorking = false;

  @override
  void initState() {
    super.initState();
    if (widget.hasPin) initializePinLockTimer();
    if (widget.biometricsEnabled) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _authenticateBiometrics());
    }
  }

  @override
  void dispose() {
    disposePinLockTimer();
    _controller.dispose();
    super.dispose();
  }

  @override
  Future<Duration?> readPinLockRemaining() => widget.onLockRemaining();

  @override
  void onPinLockStateChanged(Duration? remaining) {
    if (remaining != null) {
      _controller.clear();
      FocusScope.of(context).unfocus();
    }
  }

  Future<void> _submit() async {
    if (_working || (widget.hasPin && pinInputLocked)) return;
    final pin = _controller.text.trim();
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      setState(() => _error = 'Введите PIN из 4 цифр');
      return;
    }
    if (!widget.hasPin && _firstPin == null) {
      setState(() {
        _firstPin = pin;
        _error = null;
        _controller.clear();
      });
      return;
    }
    setState(() {
      _working = true;
      _error = null;
    });
    if (widget.hasPin) {
      final valid = await widget.onUnlock(pin);
      if (mounted && !valid) {
        await refreshPinLock();
        if (!mounted) return;
        setState(() {
          _working = false;
          _error = pinInputLocked ? null : 'Неверный PIN';
          _controller.clear();
        });
      }
      return;
    }
    if (pin != _firstPin) {
      setState(() {
        _working = false;
        _error = 'PIN-коды не совпадают';
        _controller.clear();
      });
      return;
    }
    await widget.onSetPin(pin);
  }

  Future<void> _authenticateBiometrics() async {
    if (_biometricWorking) return;
    setState(() {
      _biometricWorking = true;
      _error = null;
    });
    final authenticated = await widget.onBiometricUnlock();
    if (mounted && !authenticated) {
      setState(() => _biometricWorking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isConfirming = !widget.hasPin && _firstPin != null;
    final title = widget.hasPin
        ? 'Введите PIN'
        : isConfirming
            ? 'Повторите PIN'
            : 'Защитите Coinly';
    final subtitle = widget.hasPin
        ? 'Приложение заблокировано'
        : isConfirming
            ? 'Подтвердите код для входа'
            : 'Создайте PIN из 4 цифр';
    return Scaffold(
      body: _PinPanel(
        icon: Icons.lock_rounded,
        accent: _iris,
        title: title,
        subtitle: subtitle,
        children: [
          PinCellsField(
            controller: _controller,
            onSubmitted: (_) => _submit(),
            onChanged: (pin) {
              if (_error != null) setState(() => _error = null);
              if (pin.length == 4) _submit();
            },
            errorText: pinLockMessage ?? _error,
            enabled: !_working && !(widget.hasPin && pinInputLocked),
          ),
          if (_working) ...[
            const SizedBox(height: 20),
            Center(
              child: SizedBox.square(
                dimension: 20,
                child: MediaQuery.disableAnimationsOf(context)
                    ? const Icon(Icons.hourglass_top_rounded, size: 20)
                    : const CircularProgressIndicator(strokeWidth: 2),
              ),
            ),
          ],
          if (widget.biometricsEnabled) ...[
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: _biometricWorking ? null : _authenticateBiometrics,
              icon: const Icon(Icons.fingerprint_rounded),
              label: Text(_biometricWorking
                  ? 'Ожидаем подтверждение…'
                  : 'Войти по биометрии'),
            ),
          ],
        ],
      ),
    );
  }
}
