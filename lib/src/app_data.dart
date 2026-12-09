part of '../main.dart';

const _storedMaterialIcons = <IconData>[
  Icons.payments_rounded,
  Icons.shopping_basket_rounded,
  Icons.work_rounded,
  Icons.local_taxi_rounded,
  Icons.local_cafe_rounded,
  Icons.music_note_rounded,
  Icons.credit_card_rounded,
  Icons.account_balance_wallet_rounded,
  Icons.savings_rounded,
  Icons.account_balance_rounded,
  Icons.sell_rounded,
  Icons.directions_car_rounded,
  Icons.home_rounded,
  Icons.favorite_rounded,
  Icons.shopping_bag_rounded,
  Icons.sports_esports_rounded,
  Icons.celebration_rounded,
  Icons.swap_horiz_rounded,
  Icons.north_east_rounded,
  Icons.south_west_rounded,
];

IconData _storedMaterialIcon(int? codePoint, IconData fallback) {
  for (final icon in _storedMaterialIcons) {
    if (icon.codePoint == codePoint) {
      return icon;
    }
  }
  return fallback;
}

class MoneyTransaction {
  const MoneyTransaction(
      this.title, this.subtitle, this.amount, this.icon, this.color,
      {this.kind = TransactionKind.expense,
      this.account,
      this.fromAccount,
      this.date,
      this.category,
      this.goal,
      this.debt});
  final String title, subtitle;
  final double amount;
  final IconData icon;
  final Color color;
  final TransactionKind kind;
  final String? account;
  final String? fromAccount;
  final DateTime? date;

  /// Expense category. Older records kept it only in [title].
  final String? category;

  /// Savings goal that received a [TransactionKind.savings] deposit.
  final String? goal;
  final DebtChange? debt;

  bool get movesMoney => kind != TransactionKind.debt || account != null;

  /// The category an expense belongs to, or null for other kinds.
  String? get categoryName =>
      kind == TransactionKind.expense ? (category ?? title) : null;

  MoneyTransaction copyWith({
    String? title,
    String? subtitle,
    double? amount,
    IconData? icon,
    Color? color,
    String? account,
    bool clearAccount = false,
    String? fromAccount,
    DateTime? date,
    String? category,
    String? goal,
  }) =>
      MoneyTransaction(
        title ?? this.title,
        subtitle ?? this.subtitle,
        amount ?? this.amount,
        icon ?? this.icon,
        color ?? this.color,
        kind: kind,
        account: clearAccount ? null : account ?? this.account,
        fromAccount: fromAccount ?? this.fromAccount,
        date: date ?? this.date,
        category: category ?? this.category,
        goal: goal ?? this.goal,
        debt: debt,
      );

  Map<String, dynamic> toJson() => {
        'title': title,
        'subtitle': subtitle,
        'amount': amount,
        'icon': icon.codePoint,
        'color': color.toARGB32(),
        'kind': kind.name,
        'account': account,
        'fromAccount': fromAccount,
        'date': date?.toIso8601String(),
        if (category != null) 'category': category,
        if (goal != null) 'goal': goal,
        ...?debt?.toJson(),
      };

  factory MoneyTransaction.fromJson(Map<String, dynamic> json) {
    final kindName = json['kind'] as String?;
    final kind = TransactionKind.values.firstWhere(
      (item) => item.name == kindName,
      orElse: () => TransactionKind.expense,
    );
    final debt =
        kind == TransactionKind.debt ? DebtChange.tryFromJson(json) : null;
    final fallback = kind == TransactionKind.transfer
        ? Icons.swap_horiz_rounded
        : debt?.direction.icon ?? Icons.payments_rounded;
    final codePoint = (json['icon'] as num?)?.toInt();
    return MoneyTransaction(
      json['title'] as String? ?? 'Операция',
      json['subtitle'] as String? ?? '',
      (json['amount'] as num?)?.toDouble() ?? 0,
      codePoint == Icons.payments_rounded.codePoint
          ? fallback
          : _storedMaterialIcon(codePoint, fallback),
      Color((json['color'] as num?)?.toInt() ?? _iris.toARGB32()),
      kind: kind,
      account: json['account'] as String?,
      fromAccount: json['fromAccount'] as String?,
      date: DateTime.tryParse(json['date'] as String? ?? ''),
      category: _nonEmptyString(json['category']),
      goal: _nonEmptyString(json['goal']),
      debt: debt,
    );
  }
}

String? _nonEmptyString(Object? value) =>
    value is String && value.trim().isNotEmpty ? value : null;

/// [savings] moves money from an account into a savings goal: the account
/// balance decreases, but it is neither an expense nor an income.
enum TransactionKind { expense, income, transfer, savings, debt }

enum _TransactionExportFormat {
  csv('CSV', 'csv', 'text/csv'),
  txt('TXT', 'txt', 'text/plain'),
  md('Markdown', 'md', 'text/markdown');

  const _TransactionExportFormat(this.label, this.extension, this.mimeType);
  final String label;
  final String extension;
  final String mimeType;
}

class BudgetAccount {
  BudgetAccount(this.name, this.type, this.balance, this.icon, this.color);
  String name;
  final String type;
  double balance;
  final IconData icon;
  final Color color;

  Map<String, dynamic> toJson() => {
        'name': name,
        'type': type,
        'balance': balance,
        'icon': icon.codePoint,
        'color': color.toARGB32(),
      };

  factory BudgetAccount.fromJson(Map<String, dynamic> json) => BudgetAccount(
        json['name'] as String? ?? 'Счёт',
        json['type'] as String? ?? 'Счёт',
        (json['balance'] as num?)?.toDouble() ?? 0,
        _storedMaterialIcon(
            (json['icon'] as num?)?.toInt(), Icons.account_balance_rounded),
        Color((json['color'] as num?)?.toInt() ?? _iris.toARGB32()),
      );
}

class FinanceCategory {
  FinanceCategory(this.name, this.icon, this.color);
  String name;
  final IconData icon;
  final Color color;

  Map<String, dynamic> toJson() => {
        'name': name,
        'icon': icon.codePoint,
        'color': color.toARGB32(),
      };

  factory FinanceCategory.fromJson(Map<String, dynamic> json) =>
      FinanceCategory(
        json['name'] as String? ?? 'Категория',
        _storedMaterialIcon(
            (json['icon'] as num?)?.toInt(), Icons.sell_rounded),
        Color((json['color'] as num?)?.toInt() ?? _iris.toARGB32()),
      );
}

class SavingsGoal {
  SavingsGoal(this.name, this.target, this.saved, this.color);

  String name;
  double target;
  double saved;
  Color color;

  double get progress {
    if (target <= 0) return 0;
    return (saved / target).clamp(0, 1).toDouble();
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'target': target,
        'saved': saved,
        'color': color.toARGB32(),
      };

  factory SavingsGoal.fromJson(Map<String, dynamic> json) => SavingsGoal(
        (json['name'] as String? ?? 'Цель').trim(),
        (json['target'] as num?)?.toDouble() ?? 0,
        (json['saved'] as num?)?.toDouble() ?? 0,
        Color((json['color'] as num?)?.toInt() ?? _mint.toARGB32()),
      );
}

class CardDetails {
  CardDetails(this.title, this.bank, this.currency, this.number, this.expiry);
  String title;
  String bank;
  String currency;
  String number;
  String expiry;

  String get lastFour => _lastFour(number);
  bool get hasFullNumber => RegExp(r'^\d{12,19}$').hasMatch(number);

  Map<String, dynamic> toJson() => {
        'title': title,
        'bank': bank,
        'currency': currency,
        'number': number,
        'expiry': expiry,
      };

  factory CardDetails.fromJson(Map<String, dynamic> json) => CardDetails(
        json['title'] as String? ?? 'Карта',
        json['bank'] as String? ?? '',
        json['currency'] as String? ?? 'BYN',
        (json['number'] as String? ?? json['lastFour'] as String? ?? '')
            .replaceAll(RegExp(r'[^0-9]'), ''),
        json['expiry'] as String? ?? '',
      );
}

class AppStorage {
  static const _languageKey = 'coinly_interface_language_v1';
  static const _darkThemeKey = 'coinly_dark_theme_v1';
  static const _dataKey = 'coinly_data_v2';
  static const _legacyDataKey = 'coinly_data_v1';
  static const _cardsKey = 'coinly_card_details_v3';
  static const _previousCardsKey = 'coinly_card_details_v2';
  static const _legacyCardsKey = 'coinly_card_details_v1';
  static const _financialClearMarkerKey = 'coinly_financial_clear_pending_v1';
  static const _onboardingCompletedKey = 'coinly_onboarding_completed_v1';
  static const _interfaceTourKey = 'coinly_interface_tour_in_progress_v1';
  static const _pinCredentialKey = 'coinly_pin_credential_v3';
  static const _pinHashKey = 'coinly_pin_hash_v1';
  static const _pinSaltKey = 'coinly_pin_salt_v1';
  static const _biometricsKey = 'coinly_biometrics_enabled_v1';
  static const _biometricsAfterPin = 'after_pin';
  static const _lockDelaySecondsKey = 'coinly_lock_delay_seconds_v1';
  static const _failedPinAttemptsKey = 'coinly_failed_pin_attempts_v1';
  static const _pinLockUntilKey = 'coinly_pin_lock_until_v1';
  static const _fourDigitPinMigrationKey =
      'coinly_four_digit_pin_reset_completed_v1';
  static const _pinIterations = 600000;
  static final _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  static const _widgetHideAmountsKey = 'coinly_widget_hide_amounts_v1';

  Future<bool> loadDarkTheme() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      return preferences.getBool(_darkThemeKey) ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> saveDarkTheme(bool dark) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_darkThemeKey, dark);
  }

  /// Null until the user chooses; the app then hides amounts when a PIN is set.
  Future<bool?> widgetAmountsHidden() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      return preferences.getBool(_widgetHideAmountsKey);
    } catch (_) {
      return null;
    }
  }

  Future<void> setWidgetAmountsHidden(bool hidden) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_widgetHideAmountsKey, hidden);
  }

  static const _reminderEnabledKey = 'coinly_reminder_enabled_v1';
  static const _reminderMinutesKey = 'coinly_reminder_minutes_v1';

  /// Whether the evening reminder is on, and its time in minutes after midnight.
  Future<(bool, int)> reminderSettings() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final minutes = preferences.getInt(_reminderMinutesKey);
      return (
        preferences.getBool(_reminderEnabledKey) ?? false,
        minutes != null && minutes >= 0 && minutes < 24 * 60
            ? minutes
            : _defaultReminderMinutes,
      );
    } catch (_) {
      return (false, _defaultReminderMinutes);
    }
  }

  Future<void> saveReminderSettings(bool enabled, int minutes) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_reminderEnabledKey, enabled);
    await preferences.setInt(_reminderMinutesKey, minutes);
  }

  Future<AppLanguage> loadLanguage() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      return preferences.getString(_languageKey) == 'en'
          ? AppLanguage.english
          : AppLanguage.russian;
    } catch (_) {
      return AppLanguage.russian;
    }
  }

  Future<void> saveLanguage(AppLanguage language) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(
      _languageKey,
      language == AppLanguage.english ? 'en' : 'ru',
    );
  }

  Future<AppData?> loadData() async {
    try {
      final secureSource = await _secure.read(key: _dataKey);
      if (secureSource != null) {
        return AppData.fromJson(
            Map<String, dynamic>.from(jsonDecode(secureSource)));
      }
      final preferences = await SharedPreferences.getInstance();
      final legacySource = preferences.getString(_legacyDataKey);
      if (legacySource == null) return null;
      final data =
          AppData.fromJson(Map<String, dynamic>.from(jsonDecode(legacySource)));
      await _secure.write(key: _dataKey, value: legacySource);
      await preferences.remove(_legacyDataKey);
      return data;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveData(AppData data) async {
    await _secure.write(key: _dataKey, value: jsonEncode(data.toJson()));
    // Data in previous versions was plaintext SharedPreferences. Clean it up
    // in case an app update did not pass through loadData first.
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_legacyDataKey);
  }

  Future<List<CardDetails>?> loadCards() async {
    try {
      final currentSource = await _secure.read(key: _cardsKey);
      final previousSource = currentSource == null
          ? await _secure.read(key: _previousCardsKey)
          : null;
      final legacySource = currentSource == null && previousSource == null
          ? await _secure.read(key: _legacyCardsKey)
          : null;
      final source = currentSource ?? previousSource ?? legacySource;
      if (source == null) return null;
      final decoded = jsonDecode(source) as List<dynamic>;
      final cards = decoded
          .whereType<Map>()
          .map((item) => CardDetails.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      if (currentSource == null) {
        // Keep card data only in the current protected-storage record.
        await saveCards(cards);
      }
      return cards;
    } catch (_) {
      return null;
    }
  }

  Future<void> saveCards(List<CardDetails> cards) async {
    await _secure.write(
      key: _cardsKey,
      value: jsonEncode(cards.map((card) => card.toJson()).toList()),
    );
    await _secure.delete(key: _previousCardsKey);
    await _secure.delete(key: _legacyCardsKey);
  }

  Future<void> clearFinancialData(AppData emptyData) async {
    final marker =
        jsonEncode({'data': emptyData.toJson(), 'cards': <Object>[]});
    await _secure.write(key: _financialClearMarkerKey, value: marker);
    await _finishFinancialClear(marker);
  }

  Future<Map<String, dynamic>> backupSettings({required bool dark}) async {
    final pinCredential = await _secure.read(key: _pinCredentialKey);
    final biometrics = await _secure.read(key: _biometricsKey);
    if (pinCredential == null && await hasPin()) {
      throw const FormatException('PIN credential could not be backed up');
    }
    final (reminder, minutes) = await reminderSettings();
    final settings = <String, dynamic>{
      'language': (await loadLanguage()).name,
      'dark': dark,
      'widgetAmountsHidden': await widgetAmountsHidden(),
      'reminderEnabled': reminder,
      'reminderMinutes': minutes,
      'lockDelaySeconds': (await lockDelay()).inSeconds,
      'pinCredential': pinCredential,
      'biometricsEnabled': pinCredential != null &&
          (biometrics == 'true' || biometrics == _biometricsAfterPin),
    };
    if (!_validBackupSettings(settings)) {
      throw const FormatException('Invalid Coinly backup settings');
    }
    return settings;
  }

  bool _validBackupSettings(Map<String, dynamic> settings) {
    final minutes = settings['reminderMinutes'];
    final pin = settings['pinCredential'];
    final hidden = settings['widgetAmountsHidden'];
    if (!AppLanguage.values
            .any((language) => language.name == settings['language']) ||
        settings['dark'] is! bool ||
        (hidden != null && hidden is! bool) ||
        settings['reminderEnabled'] is! bool ||
        minutes is! int ||
        minutes < 0 ||
        minutes >= 24 * 60 ||
        !_lockDelayOptions
            .any((delay) => delay.inSeconds == settings['lockDelaySeconds']) ||
        settings['biometricsEnabled'] is! bool) {
      return false;
    }
    if (pin == null) return settings['biometricsEnabled'] == false;
    if (pin is! String || pin.length > 200) return false;
    final credential = _decodePinCredential(pin);
    final key = RegExp(r'^[A-Za-z0-9_-]{43}=$');
    return credential != null &&
        key.hasMatch(credential['salt']!) &&
        key.hasMatch(credential['hash']!.substring(3));
  }

  Future<void> restoreBackup(AppData data, List<CardDetails> cards,
      Map<String, dynamic> settings) async {
    if (!_validBackupSettings(settings)) {
      throw const FormatException('Invalid Coinly backup settings');
    }
    // Keep an encrypted recovery marker until every part is restored.
    final marker = jsonEncode({
      'data': data.toJson(),
      'cards': cards.map((card) => card.toJson()).toList(),
      'settings': settings,
    });
    await _secure.write(key: _financialClearMarkerKey, value: marker);
    await _finishFinancialClear(marker);
  }

  Future<void> recoverPendingFinancialClear() async {
    try {
      final marker = await _secure.read(key: _financialClearMarkerKey);
      if (marker != null) await _finishFinancialClear(marker);
    } catch (_) {
      // The next app start will retry while the recovery marker remains.
    }
  }

  Future<bool> onboardingCompleted() async {
    try {
      return await _secure.read(key: _onboardingCompletedKey) == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> setOnboardingCompleted() =>
      _secure.write(key: _onboardingCompletedKey, value: 'true');

  Future<bool> interfaceTourInProgress() async {
    try {
      return await _secure.read(key: _interfaceTourKey) == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> beginInterfaceTour() =>
      _secure.write(key: _interfaceTourKey, value: 'true');

  Future<void> completeInterfaceTour() async {
    await setOnboardingCompleted();
    await _secure.delete(key: _interfaceTourKey);
  }

  Future<void> resetInterruptedInterfaceTour() async {
    await Future.wait([
      _secure.delete(key: _interfaceTourKey),
      _secure.delete(key: _onboardingCompletedKey),
      _secure.delete(key: _dataKey),
      _secure.delete(key: _cardsKey),
      _secure.delete(key: _previousCardsKey),
      _secure.delete(key: _legacyCardsKey),
    ]);
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_legacyDataKey);
  }

  Future<void> _finishFinancialClear(String marker) async {
    final payload = Map<String, dynamic>.from(jsonDecode(marker) as Map);
    final data = Map<String, dynamic>.from(payload['data'] as Map);
    final cards = payload['cards'] as List? ?? const <Object>[];
    await _secure.write(key: _dataKey, value: jsonEncode(data));
    await _secure.write(key: _cardsKey, value: jsonEncode(cards));
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_legacyDataKey);
    await _secure.delete(key: _previousCardsKey);
    await _secure.delete(key: _legacyCardsKey);
    if (payload['settings'] case final Map<String, dynamic> settings) {
      await _restoreBackupSettings(settings, preferences);
    }
    await _secure.delete(key: _financialClearMarkerKey);
  }

  Future<void> _restoreBackupSettings(
      Map<String, dynamic> settings, SharedPreferences preferences) async {
    await saveLanguage(AppLanguage.values
        .firstWhere((language) => language.name == settings['language']));
    await saveDarkTheme(settings['dark'] as bool);
    final widgetVisibility = settings['widgetAmountsHidden'];
    if (widgetVisibility is bool) {
      await setWidgetAmountsHidden(widgetVisibility);
    } else {
      await preferences.remove(_widgetHideAmountsKey);
    }
    await saveReminderSettings(settings['reminderEnabled'] as bool,
        settings['reminderMinutes'] as int);
    await setLockDelay(Duration(seconds: settings['lockDelaySeconds'] as int));
    await clearPin();
    if (settings['pinCredential'] case final String pin) {
      await _secure.write(key: _pinCredentialKey, value: pin);
      if (settings['biometricsEnabled'] == true) {
        await _secure.write(key: _biometricsKey, value: _biometricsAfterPin);
      }
    }
    await completeInterfaceTour();
  }

  Future<bool> hasPin() async {
    try {
      final values = await Future.wait([
        _secure.read(key: _pinCredentialKey),
        _secure.read(key: _pinHashKey),
      ]);
      // A damaged secure record must not silently disable the app lock.
      // Verification will reject it, which is safer than exposing data.
      return values[0] != null || values[1] != null;
    } catch (_) {
      return false;
    }
  }

  Future<bool> biometricsEnabled() async {
    try {
      return await _secure.read(key: _biometricsKey) == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> setBiometricsEnabled(bool enabled) => _secure.write(
        key: _biometricsKey,
        value: enabled.toString(),
      );

  Future<Duration> lockDelay() async {
    try {
      final seconds = int.tryParse(
        await _secure.read(key: _lockDelaySecondsKey) ?? '',
      );
      if (seconds == null ||
          !_lockDelayOptions.any((delay) => delay.inSeconds == seconds)) {
        return _defaultLockDelay;
      }
      return Duration(seconds: seconds);
    } catch (_) {
      return _defaultLockDelay;
    }
  }

  Future<void> setLockDelay(Duration delay) => _secure.write(
        key: _lockDelaySecondsKey,
        value: delay.inSeconds.toString(),
      );

  Future<void> setPin(String pin) async {
    if (!RegExp(r'^\d{4}$').hasMatch(pin)) {
      throw ArgumentError.value(pin, 'pin', 'PIN must contain 4 digits');
    }
    await _storePin(pin);
  }

  Future<void> clearPin() async {
    await _secure.delete(key: _pinCredentialKey);
    await _secure.delete(key: _pinHashKey);
    await _secure.delete(key: _pinSaltKey);
    await _secure.delete(key: _biometricsKey);
    await _clearFailedPinAttempts();
  }

  Future<void> resetPinForFourDigitMigration() async {
    try {
      if (await _secure.read(key: _fourDigitPinMigrationKey) == 'done') return;
      // Older MVP builds allowed a 4–6 digit PIN, but its verifier does not
      // encode the original length. This user-requested one-time migration
      // resets that old app lock without touching financial data.
      await clearPin();
      await _secure.write(key: _fourDigitPinMigrationKey, value: 'done');
    } catch (_) {
      // Secure storage errors are handled by the normal first-run flow.
    }
  }

  Future<void> _storePin(String pin) async {
    final random = math.Random.secure();
    final salt =
        base64UrlEncode(List<int>.generate(32, (_) => random.nextInt(256)));
    final hash = await _derivePinHash(salt, pin);
    await _writePinCredential(salt, 'v2:$hash');
    await _clearFailedPinAttempts();
  }

  // A PIN verifier must be replaced atomically. Keeping its salt and hash
  // together prevents a failed PIN change from disabling the old app lock.
  Future<void> _writePinCredential(String salt, String hash) async {
    await _secure.write(
      key: _pinCredentialKey,
      value: jsonEncode({'version': 2, 'salt': salt, 'hash': hash}),
    );
  }

  Future<bool> verifyPin(String pin) async {
    try {
      final stored = await Future.wait([
        _secure.read(key: _pinLockUntilKey),
        _secure.read(key: _pinCredentialKey),
        _secure.read(key: _pinHashKey),
        _secure.read(key: _pinSaltKey),
      ]);
      final lockUntil = int.tryParse(stored[0] ?? '0') ?? 0;
      if (DateTime.now().millisecondsSinceEpoch < lockUntil) return false;
      if (lockUntil > 0) await _clearFailedPinAttempts();
      final credential = _decodePinCredential(stored[1]);
      final hash = credential?['hash'] ?? stored[2];
      final salt = credential?['salt'] ?? stored[3];
      if (hash == null || salt == null) return false;

      final valid = hash.startsWith('v2:')
          ? _constantTimeEquals(
              hash.substring(3), await _derivePinHash(salt, pin))
          : _constantTimeEquals(hash, _legacyPinHash(salt, pin));
      if (!valid) {
        await _recordFailedPinAttempt();
        return false;
      }

      // A successful unlock is the only safe time to migrate a legacy
      // verifier. Existing v2 credentials can be migrated without running
      // the intentionally expensive PBKDF2 calculation a second time.
      if (credential == null && hash.startsWith('v2:')) {
        await _writePinCredential(salt, hash);
        await _clearFailedPinAttempts();
      } else if (!hash.startsWith('v2:')) {
        await _storePin(pin);
      } else {
        await _clearFailedPinAttempts();
      }
      if (await _secure.read(key: _biometricsKey) == _biometricsAfterPin) {
        await setBiometricsEnabled(true);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<Duration?> pinLockRemaining() async {
    try {
      final lockUntil =
          int.tryParse(await _secure.read(key: _pinLockUntilKey) ?? '0') ?? 0;
      final milliseconds = lockUntil - DateTime.now().millisecondsSinceEpoch;
      if (milliseconds <= 0) return null;
      return Duration(milliseconds: milliseconds);
    } catch (_) {
      return null;
    }
  }

  Future<String> _derivePinHash(String salt, String pin) =>
      Isolate.run(() => _derivePinKey(salt, pin, _pinIterations));

  Future<void> _recordFailedPinAttempt() async {
    final failures =
        (int.tryParse(await _secure.read(key: _failedPinAttemptsKey) ?? '0') ??
                0) +
            1;
    if (failures >= 5) {
      await _secure.write(
        key: _pinLockUntilKey,
        value: DateTime.now()
            .add(const Duration(seconds: 30))
            .millisecondsSinceEpoch
            .toString(),
      );
      await _secure.delete(key: _failedPinAttemptsKey);
      return;
    }
    await _secure.write(key: _failedPinAttemptsKey, value: '$failures');
  }

  Future<void> _clearFailedPinAttempts() async {
    await Future.wait([
      _secure.delete(key: _failedPinAttemptsKey),
      _secure.delete(key: _pinLockUntilKey),
    ]);
  }

  Map<String, String>? _decodePinCredential(String? encoded) {
    if (encoded == null) return null;
    try {
      final value = jsonDecode(encoded);
      if (value is! Map || value['version'] != 2) return null;
      final salt = value['salt'];
      final hash = value['hash'];
      if (salt is! String ||
          salt.isEmpty ||
          hash is! String ||
          !hash.startsWith('v2:')) {
        return null;
      }
      return {'salt': salt, 'hash': hash};
    } catch (_) {
      return null;
    }
  }

  String _legacyPinHash(String salt, String pin) =>
      sha256.convert(utf8.encode('$salt:$pin')).toString();
}

//noinspection SpellCheckingInspection
String _derivePinKey(String encodedSalt, String pin, int iterations) {
  final mac = Hmac(sha256, utf8.encode(pin));
  final salt = base64Url.decode(base64Url.normalize(encodedSalt));
  final firstBlock = <int>[...salt, 0, 0, 0, 1];
  var u = mac.convert(firstBlock).bytes;
  final result = List<int>.from(u);
  for (var iteration = 1; iteration < iterations; iteration++) {
    u = mac.convert(u).bytes;
    for (var index = 0; index < result.length; index++) {
      result[index] ^= u[index];
    }
  }
  return base64UrlEncode(result);
}

bool _constantTimeEquals(String left, String right) {
  final leftBytes = utf8.encode(left);
  final rightBytes = utf8.encode(right);
  var difference = leftBytes.length ^ rightBytes.length;
  final length = math.max(leftBytes.length, rightBytes.length);
  for (var index = 0; index < length; index++) {
    final leftByte = index < leftBytes.length ? leftBytes[index] : 0;
    final rightByte = index < rightBytes.length ? rightBytes[index] : 0;
    difference |= leftByte ^ rightByte;
  }
  return difference == 0;
}

class AppData {
  const AppData({
    required this.transactions,
    required this.balance,
    required this.accounts,
    required this.categories,
    required this.goals,
    required this.currency,
    this.quickExpenses = const [],
  });

  final List<MoneyTransaction> transactions;
  final double balance;
  final List<BudgetAccount> accounts;
  final List<FinanceCategory> categories;
  final List<SavingsGoal> goals;
  final String currency;
  final List<QuickExpense> quickExpenses;

  factory AppData.defaults() => AppData(
        transactions: [
          MoneyTransaction(
            'Продукты',
            'Евроопт · Сегодня',
            -78.40,
            Icons.shopping_basket_rounded,
            _coral,
            account: 'Основная карта',
            date: DateTime.now(),
          ),
          MoneyTransaction(
            'Зарплата',
            'БелАгро · Сегодня',
            2450,
            Icons.work_rounded,
            _mint,
            kind: TransactionKind.income,
            account: 'Основная карта',
            date: DateTime.now(),
          ),
          MoneyTransaction(
            'Такси',
            'Яндекс Go · Вчера',
            -16.20,
            Icons.local_taxi_rounded,
            _iris,
            account: 'Основная карта',
            date: DateTime.now().subtract(const Duration(days: 1)),
          ),
          MoneyTransaction(
            'Кофе',
            'Coffee Lab · Вчера',
            -7.50,
            Icons.local_cafe_rounded,
            const Color(0xFFC7A7FF),
            account: 'Основная карта',
            date: DateTime.now().subtract(const Duration(days: 1)),
          ),
          MoneyTransaction(
            'Подписка',
            'Spotify · 18 августа',
            -19.90,
            Icons.music_note_rounded,
            const Color(0xFF8AC7FF),
            account: 'Основная карта',
            date: DateTime(DateTime.now().year, 8, 18),
          ),
        ],
        balance: 4820.50,
        accounts: [
          BudgetAccount('Основная карта', 'Карта', 3240.50,
              Icons.credit_card_rounded, _iris),
          BudgetAccount('Наличные', 'Кошелёк', 380,
              Icons.account_balance_wallet_rounded, _mint),
          BudgetAccount('Накопления', 'Сбережения', 1200, Icons.savings_rounded,
              const Color(0xFFC4A5FF)),
        ],
        categories: [
          FinanceCategory('Продукты', Icons.shopping_basket_rounded, _mint),
          FinanceCategory('Транспорт', Icons.directions_car_rounded,
              const Color(0xFF92B5FF)),
          FinanceCategory(
              'Кафе', Icons.local_cafe_rounded, const Color(0xFFC7A7FF)),
          FinanceCategory('Дом', Icons.home_rounded, _iris),
          FinanceCategory('Здоровье', Icons.favorite_rounded, _coral),
          FinanceCategory(
              'Покупки', Icons.shopping_bag_rounded, const Color(0xFFB9A5FF)),
          ..._additionalBaseCategories(),
        ],
        goals: [
          SavingsGoal('Подушка безопасности', 3000, 1200, _mint),
          SavingsGoal('Поездка к морю', 2400, 760, _iris),
        ],
        currency: 'BYN',
      );

  factory AppData.empty({String currency = 'BYN'}) => AppData(
        transactions: [],
        balance: 0,
        accounts: [],
        categories: _defaultCategories(),
        goals: [],
        currency: currency,
      );

  factory AppData.demo() {
    final categories = _defaultCategories();
    final categoryByName = {
      for (final category in categories) category.name: category,
    };
    final accounts = [
      BudgetAccount(
          'Основная карта', 'Карта', 3540.80, Icons.credit_card_rounded, _iris),
      BudgetAccount('Наличные', 'Кошелёк', 428.50,
          Icons.account_balance_wallet_rounded, _mint),
      BudgetAccount('Накопления', 'Накопления', 2600, Icons.savings_rounded,
          const Color(0xFFC4A5FF)),
    ];
    final now = DateTime.now();
    final random = math.Random(26082026);
    final transactions = <MoneyTransaction>[];
    const expensePlan = [
      'Продукты',
      'Транспорт',
      'Кафе',
      'Продукты',
      'Покупки',
      'Дом',
      'Продукты',
      'Здоровье',
      'Кафе',
      'Транспорт',
      'Покупки',
    ];

    for (var monthIndex = 0; monthIndex < 6; monthIndex++) {
      final month = DateTime(now.year, now.month - 5 + monthIndex, 1);
      final daysInMonth = monthIndex == 5
          ? math.max(1, now.day)
          : DateTime(month.year, month.month + 1, 0).day;
      DateTime dateFor(int seed) =>
          DateTime(month.year, month.month, 1 + seed % daysInMonth);

      final salaryDate = dateFor(4);
      transactions.add(MoneyTransaction(
        'Зарплата',
        'Компания · ${_operationDateLabel(salaryDate)}',
        2250 + monthIndex * 70,
        Icons.work_rounded,
        _mint,
        kind: TransactionKind.income,
        account: 'Основная карта',
        date: salaryDate,
      ));

      for (var operationIndex = 0; operationIndex < 31; operationIndex++) {
        final categoryName =
            expensePlan[(operationIndex + monthIndex) % expensePlan.length];
        final category = categoryByName[categoryName]!;
        final amount = switch (categoryName) {
          'Продукты' => 35 + random.nextInt(95),
          'Транспорт' => 3 + random.nextInt(24),
          'Кафе' => 8 + random.nextInt(31),
          'Дом' => 25 + random.nextInt(135),
          'Здоровье' => 12 + random.nextInt(68),
          _ => 18 + random.nextInt(190),
        }
            .toDouble();
        final date = dateFor(operationIndex * 3 + monthIndex * 5);
        final account = operationIndex % 6 == 0 ? 'Наличные' : 'Основная карта';
        transactions.add(MoneyTransaction(
          categoryName,
          '$account · ${_operationDateLabel(date)}',
          -amount,
          category.icon,
          category.color,
          account: account,
          date: date,
          category: categoryName,
        ));
      }

      final savingsDate = dateFor(11);
      transactions.add(MoneyTransaction(
        'В накопления',
        'Основная карта → Накопления',
        250,
        Icons.swap_horiz_rounded,
        _iris,
        kind: TransactionKind.transfer,
        account: 'Накопления',
        fromAccount: 'Основная карта',
        date: savingsDate,
      ));
      final cashDate = dateFor(19);
      transactions.add(MoneyTransaction(
        'Снять наличные',
        'Основная карта → Наличные',
        120,
        Icons.swap_horiz_rounded,
        _iris,
        kind: TransactionKind.transfer,
        account: 'Наличные',
        fromAccount: 'Основная карта',
        date: cashDate,
      ));
    }

    transactions.sort((left, right) => _dateOf(right).compareTo(_dateOf(left)));
    return AppData(
      transactions: transactions,
      balance:
          accounts.fold<double>(0, (sum, account) => sum + account.balance),
      accounts: accounts,
      categories: categories,
      goals: [
        SavingsGoal('Подушка безопасности', 5000, 2600, _mint),
        SavingsGoal('Отпуск', 3200, 1180, _iris),
      ],
      currency: 'BYN',
    );
  }

  static List<FinanceCategory> _defaultCategories() => [
        FinanceCategory('Продукты', Icons.shopping_basket_rounded, _mint),
        FinanceCategory(
            'Транспорт', Icons.directions_car_rounded, const Color(0xFF92B5FF)),
        FinanceCategory(
            'Кафе', Icons.local_cafe_rounded, const Color(0xFFC7A7FF)),
        FinanceCategory('Дом', Icons.home_rounded, _iris),
        FinanceCategory('Здоровье', Icons.favorite_rounded, _coral),
        FinanceCategory(
            'Покупки', Icons.shopping_bag_rounded, const Color(0xFFB9A5FF)),
        ..._additionalBaseCategories(),
      ];

  static List<FinanceCategory> _additionalBaseCategories() => [
        FinanceCategory(
            'Игры', Icons.sports_esports_rounded, const Color(0xFF8AC7FF)),
        FinanceCategory(
            'Развлечения', Icons.celebration_rounded, const Color(0xFFFFB86B)),
      ];

  static List<CardDetails> defaultCards() => [
        CardDetails('Основная карта', 'Беларусбанк', 'BYN', '4821', '08/29'),
      ];

  Map<String, dynamic> toJson() => {
        'balance': balance,
        'transactions': transactions.map((item) => item.toJson()).toList(),
        'accounts': accounts.map((item) => item.toJson()).toList(),
        'baseCategoryVersion': 1,
        'categories': categories.map((item) => item.toJson()).toList(),
        'goals': goals.map((item) => item.toJson()).toList(),
        'quickExpenses': quickExpenses.map((item) => item.toJson()).toList(),
        'currency': currency,
      };

  factory AppData.fromJson(Map<String, dynamic> json) {
    final categories =
        _jsonList(json['categories']).map(FinanceCategory.fromJson).toList();
    if (categories.isEmpty) {
      categories.addAll(_defaultCategories());
    } else if (json['baseCategoryVersion'] == null) {
      for (final base in _additionalBaseCategories()) {
        final exists = categories.any((item) =>
            item.name.trim().toLowerCase() == base.name.toLowerCase() ||
            item.icon == base.icon);
        if (!exists) categories.add(base);
      }
    }
    return AppData(
      balance: (json['balance'] as num?)?.toDouble() ?? 0,
      transactions: resolveTransactionCategories(
        _jsonList(json['transactions']).map(MoneyTransaction.fromJson).toList(),
        categories,
      ),
      accounts:
          _jsonList(json['accounts']).map(BudgetAccount.fromJson).toList(),
      categories: categories,
      goals: _jsonList(json['goals']).map(SavingsGoal.fromJson).toList(),
      quickExpenses: _jsonList(json['quickExpenses'])
          .map(QuickExpense.tryFromJson)
          .whereType<QuickExpense>()
          .toList(),
      currency: _supportedCurrencies.contains(json['currency'])
          ? json['currency'] as String
          : 'BYN',
    );
  }
}

List<Map<String, dynamic>> _jsonList(dynamic value) => value is List
    ? value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList()
    : [];
