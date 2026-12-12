import 'dart:async';
import 'dart:convert';
import 'dart:io' show Platform;
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:ui' as ui show Image;
import 'dart:ui' show FontFeature, ImageFilter;

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' as cryptography;
import 'package:file_picker/file_picker.dart' hide AndroidOptions;
import 'package:flutter/material.dart' hide Text;
import 'package:flutter/material.dart' as material show Text;
import 'package:flutter/rendering.dart'
    show
        RenderRepaintBoundary,
        debugPaintBaselinesEnabled,
        debugPaintTextLayoutBoxes;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show
        AndroidFlutterLocalNotificationsPlugin,
        AndroidInitializationSettings,
        AndroidNotificationDetails,
        AndroidScheduleMode,
        FlutterLocalNotificationsPlugin,
        Importance,
        InitializationSettings,
        NotificationDetails,
        Priority;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:lucide_icons_flutter/lucide_icons_500.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:share_plus/share_plus.dart';
import 'package:timezone/timezone.dart' as tz;

import 'src/loan_calculation.dart';
import 'src/receipt_details.dart';

part 'src/analytics_page.dart';
part 'src/app_data.dart';
part 'src/backup.dart';
part 'src/category_details.dart';
part 'src/coinly_sheet.dart';
part 'src/coinly_theme.dart';
part 'src/dashboard.dart';
part 'src/debts.dart';
part 'src/finance_forms.dart';
part 'src/finance_pages.dart';
part 'src/goal_deposit.dart';
part 'src/home_widgets.dart';
part 'src/insights.dart';
part 'src/interface_tour.dart';
part 'src/loan_simulator.dart';
part 'src/onboarding.dart';
part 'src/quick_expenses.dart';
part 'src/reminders.dart';
part 'src/settings.dart';
part 'src/transactions_page.dart';

// cspell:ignore nifranchin

Future<void> main() async {
  LucideIcons.forceCompileTimeTreeShaking();
  WidgetsFlutterBinding.ensureInitialized();
  _disableTextDebugOverlays();
  final storage = AppStorage();
  await storage.resetPinForFourDigitMigration();
  await storage.recoverPendingFinancialClear();
  final startupValues = await Future.wait<Object?>([
    storage.loadData(),
    storage.loadCards(),
    storage.hasPin(),
    storage.biometricsEnabled(),
    storage.onboardingCompleted(),
    storage.loadLanguage(),
    storage.interfaceTourInProgress(),
    storage.lockDelay(),
    storage.loadDarkTheme(),
  ]);
  var data = startupValues[0] as AppData?;
  var cards = startupValues[1] as List<CardDetails>?;
  final hasPin = startupValues[2] as bool;
  final biometricsEnabled = startupValues[3] as bool;
  var onboardingCompleted = startupValues[4] as bool;
  final language = startupValues[5] as AppLanguage;
  final interfaceTourInProgress = startupValues[6] as bool;
  final lockDelay = startupValues[7] as Duration;
  if (interfaceTourInProgress) {
    await storage.resetInterruptedInterfaceTour();
    data = null;
    cards = null;
    onboardingCompleted = false;
  }
  if (!onboardingCompleted && (data != null || cards != null)) {
    await storage.setOnboardingCompleted();
    onboardingCompleted = true;
  }
  runApp(CoinlyApp(
    storage: storage,
    initialData: data,
    initialCards: cards,
    hasPin: hasPin,
    biometricsEnabled: biometricsEnabled,
    onboardingCompleted: onboardingCompleted,
    initialLanguage: language,
    initialLockDelay: lockDelay,
    initialDark: startupValues[8] as bool,
  ));
  unawaited(listenForHomeWidgetActions());
}

/// Keeps Flutter Inspector's text guides out of the guided-tour UI in debug.
void _disableTextDebugOverlays() {
  assert(() {
    debugPaintBaselinesEnabled = false;
    debugPaintTextLayoutBoxes = false;
    return true;
  }());
}

const _iris = Color(0xFFB7BFFF);
const _mint = Color(0xFF79C7B0);
const _coral = Color(0xFFF5A299);
const _navy = Color(0xFF10131D);
const _surface = Color(0xFF1A1E2B);
const _surfaceHigh = Color(0xFF2C3142);
const _ink = Color(0xFFF4F5FF);
const _muted = Color(0xFFA8AFC3);
const _motionCurve = Cubic(.22, 1, .36, 1);
const _quickMotion = Duration(milliseconds: 180);
const _supportedCurrencies = ['BYN', 'RUB', 'USD', 'EUR'];
String _currencySymbol(String currency) => switch (currency) {
      'BYN' => String.fromCharCode(0xE901),
      'RUB' => '₽',
      'USD' => r'$',
      'EUR' => '€',
      _ => currency,
    };

String _displayCurrency = 'BYN';

const _defaultLockDelay = Duration(seconds: 30);

const _lockDelayOptions = <Duration>[
  Duration(seconds: 30),
  Duration(minutes: 1),
  Duration(minutes: 2),
  Duration(minutes: 5),
];

String _lockDelayLabel(Duration delay) => switch (delay.inSeconds) {
      30 => 'Через 30 секунд',
      60 => 'Через 1 минуту',
      120 => 'Через 2 минуты',
      300 => 'Через 5 минут',
      _ => 'Через 30 секунд',
    };

/// A fixed-size visual currency mark. The NBRB glyph has unusual font metrics,
/// so it must not participate in measuring a whole amount string.
class _CurrencyMark extends StatelessWidget {
  const _CurrencyMark({this.color, this.fontSize = 14});

  final Color? color;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final markColor = color ?? DefaultTextStyle.of(context).style.color ?? _ink;
    final symbol = _currencySymbol(_displayCurrency);
    final scaledSize = MediaQuery.textScalerOf(context).scale(fontSize * .92);
    return SizedBox(
      width: scaledSize * .76,
      height: scaledSize * 1.22,
      child: Center(
        child: material.Text(
          symbol,
          semanticsLabel: _displayCurrency,
          style: TextStyle(
            fontFamily: symbol == String.fromCharCode(0xE901) ? 'nbrb' : null,
            color: markColor,
            fontSize: fontSize * .92,
            height: 1,
          ),
        ),
      ),
    );
  }
}

class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    super.key,
    this.style,
    this.textAlign = TextAlign.start,
    this.maxLines = 1,
    this.overflow,
  });

  final String amount;
  final TextStyle? style;
  final TextAlign textAlign;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = DefaultTextStyle.of(context)
        .style
        .merge(style)
        .copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return material.Text.rich(
      TextSpan(
        style: effectiveStyle,
        children: [
          TextSpan(text: amount),
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(left: 4),
              child: _CurrencyMark(
                color: effectiveStyle.color,
                fontSize: effectiveStyle.fontSize ?? 14,
              ),
            ),
          ),
        ],
      ),
      textAlign: textAlign,
      maxLines: maxLines,
      overflow: overflow,
    );
  }
}

class _CurrencyInputSuffix extends StatelessWidget {
  const _CurrencyInputSuffix();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 14),
        child: _CurrencyMark(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 17),
      );
}

/// Shows the currency mark inside a text field without relying on the field's
/// text style. This is required for the Belarusian-ruble glyph from `nbrb`.
class _CurrencyInputPrefix extends StatelessWidget {
  const _CurrencyInputPrefix();

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, right: 6),
        child: _CurrencyMark(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            fontSize: 22),
      );
}

AppLanguage _appLanguage = AppLanguage.russian;
final _appLanguageNotifier = ValueNotifier<AppLanguage>(_appLanguage);

enum AppLanguage {
  russian('Русский', 'Русский', '🇷🇺'),
  english('English', 'Английский', '🇬🇧');

  const AppLanguage(this.label, this.russianLabel, this.flag);
  final String label;
  final String russianLabel;
  final String flag;
}

String _tr(String source) => _appLanguage == AppLanguage.english
    ? _englishStrings[source] ?? source
    : source;

const _englishStrings = <String, String>{
  'Он нужен, чтобы учитывать доходы, расходы и переводы.':
      'An account lets you track income, expenses, and transfers.',
  'Создать счёт': 'Create account',
  'Позже': 'Later',
  'Удалить счёт?': 'Delete account?',
  'Счёт «{name}» будет удалён.': 'The account “{name}” will be deleted.',
  'Связанные операции будут удалены: {count}. Это действие нельзя отменить.':
      'Linked transactions to be deleted: {count}. This action cannot be undone.',
  'Счёт удалён': 'Account deleted',
  'Пополнить цель': 'Add to goal',
  'Введите сумму операции': 'Enter the transaction amount',
  'Откуда': 'From account',
  'Куда': 'To account',
  'Куда поступили': 'Deposit into',
  'Сохранить операцию': 'Save transaction',
  'Введите название счёта': 'Enter an account name',
  'Счёт с таким названием уже есть': 'An account with this name already exists',
  'Удалить счёт': 'Delete account',
  'Название счёта слишком длинное': 'The account name is too long',
  'Введите название цели': 'Enter a goal name',
  'Введите сумму цели больше нуля': 'Enter a goal amount greater than zero',
  'Накоплено не может быть отрицательным': 'Saved amount cannot be negative',
  'Новая цель': 'New goal',
  'Введите название карты': 'Enter a card name',
  'Введите название банка': 'Enter the bank name',
  'Введите полный номер карты': 'Enter the full card number',
  'Добавить категорию': 'Add category',
  'Введите PIN из 4 цифр': 'Enter a 4-digit PIN',
  'Неверный PIN': 'Incorrect PIN',
  'PIN-коды не совпадают': 'PINs do not match',
  'Введите PIN': 'Enter PIN',
  'Повторите PIN': 'Re-enter PIN',
  'Защитите Coinly': 'Protect Coinly',
  'Приложение заблокировано': 'Coinly is locked',
  'Подтвердите код для входа': 'Confirm your sign-in PIN',
  'Создайте PIN из 4 цифр': 'Create a 4-digit PIN',
  'Ожидаем подтверждение…': 'Waiting for confirmation…',
  'Войти по биометрии': 'Sign in with biometrics',
  'Операции Coinly': 'Coinly transactions',
  'Операции Coinly в формате {format}': 'Coinly transactions as {format}',
  'Личный бюджет': 'Personal budget',
  'Подтвердите личность для входа в Coinly':
      'Confirm your identity to open Coinly',
  'Вход в Coinly': 'Sign in to Coinly',
  'Подтвердите личность': 'Verify your identity',
  'Не удалось подготовить приложение': 'Could not prepare the app',
  'Пропустить': 'Skip',
  'Далее': 'Next',
  'Ваши деньги — под контролем': 'Your money, under control',
  'Добавляйте счета, фиксируйте расходы и всегда знайте свой общий баланс.':
      'Add accounts, record expenses, and always know your total balance.',
  'Понятная аналитика': 'Clear insights',
  'Доходы, расходы и динамика баланса собираются автоматически из ваших операций.':
      'Income, expenses, and balance trends are automatically calculated from your transactions.',
  'Начнём?': 'Ready to begin?',
  'Можно начать с чистого листа или загрузить пример с вымышленными данными, чтобы посмотреть возможности Coinly.':
      'Start with a clean slate or load fictional sample data to explore Coinly.',
  'Посмотреть пример': 'View sample',
  'Начать с чистого листа': 'Start with a clean slate',
  'Как начнём?': 'How would you like to start?',
  'Можно пройти короткое знакомство с интерфейсом на примере. После него все тестовые данные будут удалены.':
      'Take a short guided tour using sample data. All sample data will be removed afterwards.',
  'Ознакомиться с интерфейсом': 'Explore the interface',
  'Я уже использовал это приложение': 'I have used this app before',
  'Русский интерфейс': 'Russian interface',
  'Закрыть': 'Close',
  'Всё понятно?': 'All clear?',
  'Тестовые данные будут удалены, и можно будет начать вести свои финансы.':
      'Sample data will be removed, and you can start tracking your own finances.',
  'Пройти заново': 'Restart tour',
  'Понятно': 'Got it',
  'Здесь всегда видно, сколько денег на всех ваших счетах.':
      'See the total amount across all your accounts here.',
  'Ваши счета': 'Your accounts',
  'Карточки показывают остаток на карте, наличных и накоплениях. Их можно добавлять и редактировать.':
      'Cards show the balance of your bank card, cash, and savings. You can add and edit them.',
  'Расход, доход и перевод добавляются отсюда всего за несколько шагов.':
      'Add an expense, income, or transfer here in just a few steps.',
  'Теперь попробуйте сами': 'Now try it yourself',
  'Нажмите вкладку «Операции» внизу. Этот шаг нужно выполнить вручную.':
      'Tap the Transactions tab below. This step must be completed manually.',
  'Здесь хранятся все записи. Можно выбрать месяц, отфильтровать их и открыть любую для редактирования.':
      'All entries are stored here. Choose a month, filter them, or open any entry to edit it.',
  'Редактирование операции': 'Editing a transaction',
  'Нажмите на любую запись, чтобы открыть её и при необходимости изменить или удалить. Новые операции добавляются через быстрые действия на главной.':
      'Tap any entry to open it and edit or delete it if needed. Add new transactions using Quick actions on the Home tab.',
  'Сначала добавьте счёт': 'Add an account first',
  'Удалить операцию?': 'Delete transaction?',
  'Это действие нельзя отменить.': 'This action cannot be undone.',
  'Отмена': 'Cancel',
  'Удалить': 'Delete',
  'Добавьте полный номер карты в реквизитах':
      'Add the full card number in card details',
  'Скопировать номер карты?': 'Copy card number?',
  'Номер попадёт в системный буфер обмена и будет очищен через 30 секунд.':
      'The number will be copied to the system clipboard and cleared after 30 seconds.',
  'Скопировать': 'Copy',
  'Номер карты скопирован': 'Card number copied',
  'Новая резервная копия': 'New backup',
  'Без пароля': 'Without a password',
  'Создать без пароля': 'Create without a password',
  'Любой, у кого есть файл, сможет прочитать и изменить ваши финансовые данные. Реквизиты карт, настройки и PIN в копию не войдут.':
      'Anyone with the file can read and modify your financial data. Card details, settings and PIN are excluded.',
  'Пароль копии': 'Backup password',
  'Пароль защищает данные и реквизиты карт. Он понадобится для восстановления.':
      'The password protects your data and card details. You’ll need it to restore the backup.',
  'Пароль неверный или файл повреждён': 'Wrong password or damaged file',
  'Пароль': 'Password',
  'Минимум 8 символов': 'At least 8 characters',
  'Введите пароль': 'Enter the password',
  'Повторите пароль': 'Repeat the password',
  'Показать пароль': 'Show password',
  'Скрыть пароль': 'Hide password',
  'Пароли не совпадают': 'Passwords do not match',
  'Создать копию': 'Create backup',
  'Открыть копию': 'Open backup',
  'Продолжить': 'Continue',
  'Куда сохранить резервную копию?': 'Where do you want to save the backup?',
  'Резервная копия сохранена': 'Backup saved',
  'Не удалось экспортировать данные': 'Could not export data',
  'Выберите резервную копию Coinly': 'Select a Coinly backup',
  'Импортировать данные?': 'Import data?',
  'Данные, реквизиты карт, настройки и PIN будут восстановлены из копии. Если в копии включён PIN, потребуется войти с ним.':
      'Data, card details, settings, and PIN will be restored. If the backup has a PIN, use it to sign in.',
  'Текущие операции, счета, категории, цели и шаблоны будут заменены. Реквизиты карт и PIN не изменятся.':
      'Current transactions, accounts, categories, goals and templates will be replaced. Card details and PIN will stay the same.',
  'Импортировать': 'Import',
  'Данные импортированы': 'Data imported',
  'Файл слишком большой': 'File is too large',
  'Это не резервная копия Coinly': 'This is not a Coinly backup',
  'Не удалось прочитать файл': 'Could not read the file',
  'Не удалось восстановить копию': 'Could not restore the backup',
  'Очистить данные приложения?': 'Clear app data?',
  'Будут удалены операции, счета, цели, шаблоны и реквизиты карт. Рекомендуем сначала сделать экспорт данных.':
      'Transactions, accounts, goals, templates and card details will be deleted. We recommend exporting your data first.',
  'Подтвердите очищение': 'Confirm clearing',
  'Восстановить удалённые данные будет нельзя.':
      'Deleted data cannot be restored.',
  'Очистить всё': 'Clear everything',
  'Данные приложения очищены': 'App data cleared',
  'Сначала установите PIN-код': 'Set a PIN first',
  'На устройстве не настроена биометрия':
      'Biometrics are not set up on this device',
  'Не удалось подтвердить биометрию': 'Could not verify biometrics',
  'Основная валюта': 'Main currency',
  'Смена валюты не конвертирует уже введённые суммы.':
      'Changing the currency does not convert amounts you have already entered.',
  'Язык интерфейса': 'Interface language',
  'Выберите язык': 'Choose language',
  'Язык': 'Language',
  'Русский': 'Russian',
  'Английский': 'English',
  'Настройки': 'Settings',
  'Безопасность': 'Security',
  'Изменить PIN-код': 'Change PIN',
  'Установить PIN-код': 'Set PIN',
  'Код состоит из 4 цифр': 'The code has 4 digits',
  'Защита входа не включена': 'Login protection is off',
  'Отключить PIN-код': 'Disable PIN',
  'Потребуется текущий PIN-код': 'Your current PIN will be required',
  'Вход по биометрии': 'Biometric login',
  'Проверяем доступность…': 'Checking availability…',
  'Использует способ, настроенный на устройстве':
      'Uses the method set up on this device',
  'Не настроена на этом устройстве': 'Not set up on this device',
  'Установите PIN-код, чтобы включить': 'Set a PIN to enable it',
  'Блокировать после выхода': 'Lock after leaving app',
  'Сразу': 'Immediately',
  'Через 30 секунд': 'After 30 seconds',
  'Через 1 минуту': 'After 1 minute',
  'Через 2 минуты': 'After 2 minutes',
  'Через 5 минут': 'After 5 minutes',
  'Нажмите ещё раз, чтобы выйти': 'Press back again to exit',
  'Данные': 'Data',
  'Экспортировать данные': 'Export data',
  'Сохранить данные с паролем или без него':
      'Save data with or without a password',
  'Импортировать данные': 'Import data',
  'Выбрать резервную копию Coinly (.json)': 'Choose a Coinly backup (.json)',
  'Поделиться операциями': 'Share transactions',
  'CSV, TXT или Markdown': 'CSV, TXT, or Markdown',
  'Не удалось поделиться операциями': 'Could not share transactions',
  'Игры': 'Games',
  'Развлечения': 'Entertainment',
  'Ещё счета': 'More accounts',
  'Очистить данные приложения': 'Clear app data',
  'Рекомендуем сначала экспортировать данные':
      'We recommend exporting your data first',
  'создано nifranchin': 'created by nifranchin',
  'PIN должен содержать 4 цифры': 'PIN must contain 4 digits',
  'Старый PIN введён неверно': 'The current PIN is incorrect',
  'Новые PIN-коды не совпадают': 'New PIN codes do not match',
  'Введите старый PIN': 'Enter current PIN',
  'Введите новый PIN': 'Enter new PIN',
  'Создайте PIN-код': 'Create a PIN',
  'Повторите новый PIN': 'Repeat new PIN',
  'Это подтвердит изменение кода': 'This confirms the code change',
  'Ровно 4 цифры': 'Exactly 4 digits',
  'Введите PIN ещё раз': 'Enter the PIN again',
  'Сохраняем…': 'Saving…',
  'Введите текущий PIN из 4 цифр': 'Enter your current 4-digit PIN',
  'PIN-код введён неверно': 'Incorrect PIN',
  'Введите текущий PIN для подтверждения': 'Enter your current PIN to confirm',
  'Счета': 'Accounts',
  'Доходы': 'Income',
  'Расходы': 'Expenses',
  'Быстрые действия': 'Quick actions',
  'За месяц': 'This month',
  'Баланс скрыт': 'Balance hidden',
  'Цели': 'Goals',
  'Шаблоны': 'Templates',
  'Добавить шаблон': 'Add template',
  'Редактировать шаблон': 'Edit template',
  'Новый шаблон расхода': 'New expense template',
  'Удалить шаблон': 'Delete template',
  'Введите название': 'Enter a name',
  'Выберите категорию': 'Select a category',
  'Подтвердить': 'Confirm',
  'Сначала создайте счёт': 'Create an account first',
  'Долги': 'Debts',
  'Долг': 'Debt',
  'Мне должны': 'Owed to me',
  'Я должен': 'I owe',
  'Возврат': 'Repayment',
  'Пока нет записей': 'No records yet',
  'Остаток по долгам': 'Outstanding balance',
  'Добавить долг': 'Add debt',
  'Симулятор погашения кредита': 'Loan repayment simulator',
  'Симулятор кредита': 'Loan simulator',
  'Условия кредита': 'Loan terms',
  'Остаток кредита': 'Remaining principal',
  'Годовая ставка, %': 'Annual interest rate, %',
  'Осталось месяцев': 'Remaining months',
  'Досрочные взносы': 'Extra payments',
  'Ежемесячно': 'Monthly',
  'Один раз': 'One time',
  'К каждому платежу. Ежемесячный платёж сохраняется, срок сокращается.':
      'Added to each payment. The regular payment stays fixed and the term gets shorter.',
  'К ближайшему платежу. Ежемесячный платёж сохраняется, срок сокращается.':
      'Added to the next payment. The regular payment stays fixed and the term gets shorter.',
  'Взнос для варианта А': 'Extra payment for option A',
  'Взнос для варианта Б': 'Extra payment for option B',
  'Введите ставку от 0 до 1000%': 'Enter a rate between 0 and 1000%',
  'Введите срок от 1 до 600 месяцев': 'Enter a term between 1 and 600 months',
  'Рассчитать': 'Calculate',
  'Сравнение': 'Comparison',
  'Аннуитетный платёж': 'Regular monthly payment',
  'Аннуитетный график с фиксированной ставкой. Расчёт без комиссий и страховки.':
      'Fixed-rate amortization. The estimate excludes fees and insurance.',
  'Без досрочных взносов': 'No extra payments',
  'Вариант А': 'Option A',
  'Вариант Б': 'Option B',
  'Срок, мес.': 'Term, months',
  'Переплата': 'Interest paid',
  'Месяцев сэкономлено': 'Months saved',
  'Экономия на процентах': 'Interest saved',
  'Записать возврат': 'Record repayment',
  'Имя человека': 'Person’s name',
  'Введите имя человека': 'Enter the person’s name',
  'Деньги уже передали': 'Money already changed hands',
  'На какой счёт поступили': 'Received into',
  'Долг закрыт': 'Settled',
  'По возрастанию суммы': 'Smallest amount first',
  'По убыванию суммы': 'Largest amount first',
  'Возврат превышает остаток долга': 'Repayment exceeds the remaining debt',
  'Удалить запись о долге?': 'Delete this debt record?',
  'Удалите связанные возвраты перед этой записью':
      'Delete the associated repayments first',
  'Расход': 'Expense',
  'Доход': 'Income',
  'Перевод': 'Transfer',
  'Последние операции': 'Recent transactions',
  'Все': 'All',
  'Общий баланс': 'Total balance',
  'Нет операций за месяц': 'No transactions this month',
  'Первая цель накопления': 'Your first savings goal',
  'Добавьте сумму и следите за прогрессом здесь.':
      'Add an amount and track your progress here.',
  'Добавить цель': 'Add goal',
  'Цель накопления': 'Savings goal',
  'Добавить цель накопления': 'Add savings goal',
  'Завтра · Регулярный расход': 'Tomorrow · Recurring expense',
  'Операции': 'Transactions',
  'История операций': 'Transaction history',
  'Добавить счёт': 'Add account',
  'Создать первый счёт': 'Create your first account',
  'Добавить расход': 'Add expense',
  'Реквизиты карт': 'Card details',
  'Добавить реквизиты карты': 'Add card details',
  'Копировать номер карты': 'Copy card number',
  'Редактировать': 'Edit',
  'Реквизиты карты': 'Card details',
  'Редактировать карту': 'Edit card',
  'Сохранить': 'Save',
  'Новая категория': 'New category',
  'Название категории': 'Category name',
  'Название карты': 'Card name',
  'Банк': 'Bank',
  'Валюта': 'Currency',
  'Номер карты': 'Card number',
  '16–19 цифр': '16–19 digits',
  'Срок действия': 'Expiry date',
  'Введите срок в формате ММ/ГГ': 'Enter the expiry date as MM/YY',
  'Удалить реквизиты карты?': 'Delete these card details?',
  'Например, Обучение': 'For example, Education',
  'Комментарий (необязательно)': 'Comment (optional)',
  'Название': 'Name',
  'Баланс': 'Balance',
  'Скрыть баланс': 'Hide balance',
  'Показать баланс': 'Show balance',
  'Действия с картой': 'Card actions',
  'Редактировать цель': 'Edit goal',
  'Предыдущий месяц': 'Previous month',
  'Следующий месяц': 'Next month',
  'Выберите разные счета': 'Choose different accounts',
  'Осталось накопить': 'Still to save',
  'Введите корректную сумму': 'Enter a valid amount',
  'Например, карта для покупок': 'For example, shopping card',
  'Тип счёта': 'Account type',
  'Текущий баланс': 'Current balance',
  'Что хотите накопить?': 'What do you want to save for?',
  'Например, новый телефон': 'For example, a new phone',
  'Сумма цели': 'Goal amount',
  'Уже накоплено': 'Already saved',
  'Категории': 'Categories',
  'Бюджеты': 'Budgets',
  'Новый бюджет': 'New budget',
  'Общий бюджет': 'Total budget',
  'ПО КАТЕГОРИЯМ': 'BY CATEGORY',
  'Продукты': 'Groceries',
  'Кафе и рестораны': 'Cafés and restaurants',
  'Транспорт': 'Transport',
  'Покупки': 'Shopping',
  'Аналитика': 'Analytics',
  'Расходы по категориям': 'Expenses by category',
  'Доходы и расходы по месяцам': 'Monthly income and expenses',
  'Динамика баланса': 'Balance trend',
  'Доходы и расходы за последние шесть месяцев':
      'Income and expenses for the last six months',
  'за текущий месяц': 'for the current month',
  'За этот месяц пока нет расходов': 'There are no expenses this month yet',
  'Добавьте операции, чтобы увидеть динамику':
      'Add transactions to see the trend',
  'Динамика баланса. Нажмите на точку, чтобы увидеть значение':
      'Balance trend. Tap a point to view its value',
  'Новая операция': 'New transaction',
  'Редактировать операцию': 'Edit transaction',
  'Сканировать чек': 'Scan receipt',
  'Новый расход': 'New expense',
  'В коде нет данных покупки. Сфотографируйте чек целиком.':
      'The code has no purchase details. Take a photo of the whole receipt.',
  'Выберите счёт для расхода': 'Choose an account for the expense',
  'Сумма из QR-кода указана в RUB. Проверьте валюту перед сохранением.':
      'The QR amount is in RUB. Check the currency before saving.',
  'Сфотографировать чек': 'Take a receipt photo',
  'Выбрать фото': 'Choose a photo',
  'Распознаём чек…': 'Reading receipt…',
  'Проверьте сумму перед сохранением.': 'Check the amount before saving.',
  'Сумму не удалось распознать. Попробуйте другое фото или введите её вручную.':
      'Could not read the amount. Try another photo or enter it manually.',
  'Не удалось прочитать фото. Попробуйте ещё раз или заполните поля вручную.':
      'Could not read the photo. Try again or enter the details manually.',
  'Удалить операцию': 'Delete transaction',
  'Категория': 'Category',
  'Выберите счёт': 'Choose an account',
  'Категории расходов': 'Expense categories',
  'Редактировать счёт': 'Edit account',
  'Название и текущий остаток': 'Name and current balance',
  'Новый счёт': 'New account',
  'Изменить цель': 'Edit goal',
  'Главная': 'Home',
  'Карта': 'Card',
  'Кошелёк': 'Wallet',
  'Накопления': 'Savings',
  'Банковский счёт': 'Bank account',
  'Сбережения': 'Savings',
  'Дом': 'Home',
  'Здоровье': 'Health',
  'Кафе': 'Café',
  'Зарплата': 'Salary',
  'Такси': 'Taxi',
  'Кофе': 'Coffee',
  'Подписка': 'Subscription',
  'Подушка безопасности': 'Emergency fund',
  'Поездка к морю': 'Trip to the sea',
  'Отпуск': 'Vacation',
  'В накопления': 'To savings',
  'Снять наличные': 'Withdraw cash',
  'Основная карта': 'Main card',
  'Наличные': 'Cash',
  'Сегодня': 'Today',
  'Вчера': 'Yesterday',
  'янв': 'Jan',
  'фев': 'Feb',
  'мар': 'Mar',
  'апр': 'Apr',
  'май': 'May',
  'июн': 'Jun',
  'июл': 'Jul',
  'авг': 'Aug',
  'сен': 'Sep',
  'окт': 'Oct',
  'ноя': 'Nov',
  'дек': 'Dec',
  'Категория с таким названием уже есть':
      'A category with this name already exists',
  'Удалить категорию?': 'Delete category?',
  'Существующие операции сохранят эту категорию. Для связанных шаблонов нужно будет выбрать другую.':
      'Existing transactions will keep this category. Choose another category for any templates using it.',
  'Категория шаблона удалена. Выберите другую.':
      'The template’s category was deleted. Choose another one.',
  'PIN-код, 4 цифры': 'PIN, 4 digits',
  'Накопление': 'Savings',
  'Неделя': 'Week',
  'Месяц': 'Month',
  'Квартал': 'Quarter',
  'Год': 'Year',
  'Потрачено': 'Spent',
  'Операций': 'Transactions',
  'Средний чек': 'Average purchase',
  'Доля от всех расходов': 'Share of all expenses',
  'Нет операций за этот период': 'No transactions in this period',
  'Выберите месяц': 'Choose a month',
  'Поиск': 'Search',
  'Фильтры': 'Filters',
  'Название, категория, счёт или сумма': 'Name, category, account, or amount',
  'Очистить': 'Clear',
  'Сбросить фильтры': 'Reset filters',
  'Переводы': 'Transfers',
  'Ничего не найдено': 'Nothing found',
  'Период': 'Period',
  'Выбранный месяц': 'Selected month',
  'Всё время': 'All time',
  'Сумма': 'Amount',
  'от': 'from',
  'до': 'to',
  'Сбросить': 'Reset',
  'Применить': 'Apply',
  'Отложить в цель': 'Save for goal',
  'Отложить': 'Save',
  'Введите сумму больше нуля': 'Enter an amount greater than zero',
  'Списать со счёта': 'Take from account',
  'Сумма уменьшит остаток счёта и прибавится к накопленному. В расходы она не попадёт.':
      'The amount reduces the account balance and adds to the saved amount. It is not counted as an expense.',
  'Отменить пополнение цели?': 'Cancel the goal deposit?',
  'Отменить пополнение': 'Cancel deposit',
  'Виджеты и напоминания': 'Widgets and reminders',
  'Скрывать суммы на виджетах': 'Hide amounts on widgets',
  'Оформление': 'Appearance',
  'Тёмная тема': 'Dark theme',
  'Светлая тема': 'Light theme',
  'Не удалось сохранить данные': 'Could not save data',
  'Цель с таким названием уже есть': 'A goal with this name already exists',
  'Накоплено меньше суммы пополнений со счетов':
      'Amount saved is less than the recorded account deposits',
  'Сначала отмените пополнения одноимённых целей':
      'Cancel deposits for the goals with this name first',
  'Выберите цель для отмены пополнения':
      'Choose the goal to reverse the deposit from',
  'Для отмены нужен исходный счёт и достаточная сумма в цели':
      'Reversing a deposit requires the original account and sufficient goal savings',
  'Виджеты видны без PIN-кода': 'Widgets are visible without the PIN',
  'Напоминание вечером': 'Evening reminder',
  'Если за день нет ни одной операции': 'If there are no transactions that day',
  'Время напоминания': 'Reminder time',
  'Разрешите уведомления для Coinly в настройках телефона':
      'Allow notifications for Coinly in the phone settings',
};

/// A drop-in localized replacement for Material [Text].
///
/// Keeping the source language as Russian makes every existing screen use the
/// same copy while translating it at build time when English is selected.
class Text extends StatelessWidget {
  const Text(
    this.data, {
    super.key,
    this.style,
    this.strutStyle,
    this.textAlign,
    this.textDirection,
    this.locale,
    this.softWrap,
    this.overflow,
    this.textScaler,
    this.maxLines,
    this.semanticsLabel,
    this.textWidthBasis,
    this.textHeightBehavior,
    this.selectionColor,
  });

  final String data;
  final TextStyle? style;
  final StrutStyle? strutStyle;
  final TextAlign? textAlign;
  final TextDirection? textDirection;
  final Locale? locale;
  final bool? softWrap;
  final TextOverflow? overflow;
  final TextScaler? textScaler;
  final int? maxLines;
  final String? semanticsLabel;
  final TextWidthBasis? textWidthBasis;
  final TextHeightBehavior? textHeightBehavior;
  final Color? selectionColor;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<AppLanguage>(
        valueListenable: _appLanguageNotifier,
        builder: (context, _, child) => material.Text(
          _tr(data),
          style: style,
          strutStyle: strutStyle,
          textAlign: textAlign,
          textDirection: textDirection,
          locale: locale,
          softWrap: softWrap,
          overflow: overflow,
          textScaler: textScaler,
          maxLines: maxLines,
          semanticsLabel: semanticsLabel == null ? null : _tr(semanticsLabel!),
          textWidthBasis: textWidthBasis,
          textHeightBehavior: textHeightBehavior,
          selectionColor: selectionColor,
        ),
      );
}

final _moneyInputFormatter = TextInputFormatter.withFunction(
  (oldValue, newValue) =>
      RegExp(r'^\d{0,12}([,.]\d{0,2})?$').hasMatch(newValue.text)
          ? newValue
          : oldValue,
);

/// Keeps the expiry date easy to enter: `0829` becomes `08/29`.
class _ExpiryDateInputFormatter extends TextInputFormatter {
  const _ExpiryDateInputFormatter();

  @override
  TextEditingValue formatEditUpdate(
      TextEditingValue oldValue, TextEditingValue newValue) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limited = digits.substring(0, math.min(digits.length, 4));
    final formatted = limited.length > 2
        ? '${limited.substring(0, 2)}/${limited.substring(2)}'
        : limited;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

/// A field that opens its options as a bottom sheet. Unlike a popup menu it
/// remains correctly positioned when the keyboard has just been dismissed.
class _BottomSheetSelectField extends StatelessWidget {
  const _BottomSheetSelectField({
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  final String label;
  final String value;
  final List<String> options;
  final ValueChanged<String> onChanged;

  Future<void> _select(BuildContext context) async {
    FocusManager.instance.primaryFocus?.unfocus();
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!context.mounted) return;
    final selected = await _showCoinlySheet<String>(
      context,
      (sheetContext) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(title: label, icon: Icons.tune_rounded),
          const SizedBox(height: 12),
          for (final option in options)
            ListTile(
              title: Text(option),
              trailing: option == value
                  ? _CoinlyIcon(Icons.check_rounded,
                      color: Theme.of(sheetContext).colorScheme.primary)
                  : null,
              onTap: () => Navigator.pop(sheetContext, option),
            ),
        ],
      ),
    );
    if (selected != null && context.mounted) onChanged(selected);
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: InkWell(
          onTap: () => _select(context),
          borderRadius: BorderRadius.circular(18),
          child: InputDecorator(
            decoration: InputDecoration(labelText: _tr(label)),
            child: Row(children: [
              Expanded(child: Text(value)),
              const _CoinlyIcon(Icons.keyboard_arrow_down_rounded),
            ]),
          ),
        ),
      );
}

class CoinlyApp extends StatefulWidget {
  const CoinlyApp({
    super.key,
    required this.storage,
    required this.initialData,
    required this.initialCards,
    required this.hasPin,
    required this.biometricsEnabled,
    required this.onboardingCompleted,
    required this.initialLanguage,
    required this.initialLockDelay,
    this.initialDark = true,
  });

  final AppStorage storage;
  final AppData? initialData;
  final List<CardDetails>? initialCards;
  final bool hasPin;
  final bool biometricsEnabled;
  final bool onboardingCompleted;
  final AppLanguage initialLanguage;
  final Duration initialLockDelay;
  final bool initialDark;

  @override
  State<CoinlyApp> createState() => _CoinlyAppState();
}

class _CoinlyAppState extends State<CoinlyApp>
    with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late bool _dark;
  final _themeBoundary = GlobalKey();
  ui.Image? _previousFrame;
  Offset _themeOrigin = Offset.zero;
  late final _reveal = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 310),
  )..addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        setState(_releaseFrame);
      }
    });

  void _releaseFrame() {
    _previousFrame?.dispose();
    _previousFrame = null;
  }

  bool _showLaunchSplash = true;
  late bool _hasPin;
  late bool _unlocked;
  late bool _biometricsEnabled;
  late bool _onboardingCompleted;
  late AppData? _initialData;
  late List<CardDetails>? _initialCards;
  late AppLanguage _language;
  late Duration _lockDelay;
  DateTime? _backgroundedAt;
  var _startInterfaceTour = false;
  var _restoreGeneration = 0;
  final _navigatorKey = GlobalKey<NavigatorState>();

  /// Locks the app. Sheets and pages opened above the home screen are closed
  /// first, otherwise they would stay visible on top of the PIN screen.
  void _lock() {
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    _reveal.stop();
    _releaseFrame();
    setState(() => _unlocked = false);
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _hasPin = widget.hasPin;
    _dark = widget.initialDark;
    _onboardingCompleted = widget.onboardingCompleted;
    _initialData = widget.initialData;
    _initialCards = widget.initialCards;
    _language = widget.initialLanguage;
    _lockDelay = widget.initialLockDelay;
    _appLanguage = _language;
    _appLanguageNotifier.value = _language;
    // PIN protection is opt-in. Until it is enabled in Settings, the local
    // budget opens normally; after that every launch requires authentication.
    _unlocked = !_hasPin;
    _biometricsEnabled = widget.biometricsEnabled && _hasPin;
    Future<void>.delayed(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _showLaunchSplash = false);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _reveal.dispose();
    _releaseFrame();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!_hasPin) return;
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      _backgroundedAt ??= DateTime.now();
      return;
    }
    if (state == AppLifecycleState.resumed) {
      final leftAt = _backgroundedAt;
      _backgroundedAt = null;
      if (leftAt != null &&
          DateTime.now().difference(leftAt) >= _lockDelay &&
          mounted) {
        _lock();
      }
      return;
    }
    if (state == AppLifecycleState.detached && mounted) {
      _lock();
    }
  }

  Future<void> _setPin(String pin) async {
    await widget.storage.setPin(pin);
    if (mounted) {
      setState(() {
        _hasPin = true;
        _unlocked = true;
      });
    }
  }

  Future<bool> _unlock(String pin) async {
    final valid = await widget.storage.verifyPin(pin);
    if (valid && mounted) await _openStoredBudget();
    return valid;
  }

  Future<void> _openStoredBudget() async {
    final biometrics = await widget.storage.biometricsEnabled();
    final data = await widget.storage.loadData();
    final cards = await widget.storage.loadCards();
    if (!mounted) return;
    setState(() {
      _initialData = data ?? _initialData;
      _initialCards = cards ?? _initialCards;
      _unlocked = true;
      _biometricsEnabled = biometrics;
    });
  }

  Future<bool> _verifyPin(String pin) => widget.storage.verifyPin(pin);

  Future<Duration?> _pinLockRemaining() => widget.storage.pinLockRemaining();

  Future<void> _removePin() async {
    await widget.storage.clearPin();
    if (mounted) {
      setState(() {
        _hasPin = false;
        _biometricsEnabled = false;
        _unlocked = true;
      });
    }
  }

  Future<bool> _unlockWithBiometrics() async {
    final auth = LocalAuthentication();
    try {
      final supported = await auth.isDeviceSupported();
      final available = await auth.getAvailableBiometrics();
      if (!supported || available.isEmpty) return false;
      final authenticated = await auth.authenticate(
        localizedReason: _tr('Подтвердите личность для входа в Coinly'),
        biometricOnly: true,
        persistAcrossBackgrounding: true,
        authMessages: [
          AndroidAuthMessages(
            signInTitle: _tr('Вход в Coinly'),
            signInHint: _tr('Подтвердите личность'),
            cancelButton: _tr('Отмена'),
          ),
        ],
      );
      if (authenticated && mounted && !_unlocked) await _openStoredBudget();
      return authenticated;
    } on LocalAuthException {
      return false;
    }
  }

  Future<bool> _enableBiometrics() async {
    final authenticated = await _unlockWithBiometrics();
    if (!authenticated) return false;
    await widget.storage.setBiometricsEnabled(true);
    if (mounted) setState(() => _biometricsEnabled = true);
    return true;
  }

  Future<void> _setBiometricsEnabled(bool enabled) async {
    await widget.storage.setBiometricsEnabled(enabled);
    if (mounted) setState(() => _biometricsEnabled = enabled);
  }

  Future<void> _setLockDelay(Duration delay) async {
    await widget.storage.setLockDelay(delay);
    if (mounted) setState(() => _lockDelay = delay);
  }

  Future<void> _setLanguage(AppLanguage language) async {
    if (language == _language) return;
    _appLanguage = language;
    _appLanguageNotifier.value = language;
    setState(() => _language = language);
    await widget.storage.saveLanguage(language);
  }

  void _toggleTheme(Offset origin) {
    final context = _themeBoundary.currentContext;
    final boundary = context?.findRenderObject();
    _reveal.stop();
    _releaseFrame();
    if (context != null &&
        boundary is RenderRepaintBoundary &&
        boundary.hasSize &&
        !boundary.size.isEmpty &&
        !MediaQuery.disableAnimationsOf(context)) {
      _themeOrigin = boundary.globalToLocal(origin);
      _previousFrame = boundary.toImageSync(
        pixelRatio: math.min(2.0, MediaQuery.devicePixelRatioOf(context)),
      );
      _reveal.forward(from: 0);
    }
    _commitTheme(!_dark);
  }

  void _commitTheme(bool dark) {
    setState(() => _dark = dark);
    unawaited(widget.storage.saveDarkTheme(dark));
  }

  Future<void> _applyRestoredBackup(
      AppData data, List<CardDetails> cards) async {
    final hasPin = await widget.storage.hasPin();
    final language = await widget.storage.loadLanguage();
    final dark = await widget.storage.loadDarkTheme();
    final lockDelay = await widget.storage.lockDelay();
    final hideAmounts = await widget.storage.widgetAmountsHidden() ?? hasPin;
    final (reminder, minutes) = await widget.storage.reminderSettings();
    if (!mounted) return;
    _navigatorKey.currentState?.popUntil((route) => route.isFirst);
    setState(() {
      _initialData = data;
      _initialCards = cards;
      _language = language;
      _appLanguage = language;
      _appLanguageNotifier.value = language;
      _dark = dark;
      _lockDelay = lockDelay;
      _hasPin = hasPin;
      _unlocked = !hasPin;
      _biometricsEnabled = false;
      _backgroundedAt = null;
      _startInterfaceTour = false;
      _restoreGeneration++;
    });
    unawaited(syncHomeWidgets(homeWidgetSnapshot(
      transactions: data.transactions,
      categories: data.categories,
      balance: data.accounts
          .fold<double>(0, (total, account) => total + account.balance),
      currency: data.currency,
      hideAmounts: hideAmounts,
    )));
    unawaited(DailyReminder.reschedule(
      enabled: reminder,
      minutes: minutes,
      transactions: data.transactions,
    ));
  }

  Future<void> _completeOnboarding(bool startInterfaceTour) async {
    final data = startInterfaceTour ? AppData.demo() : AppData.empty();
    final cards = <CardDetails>[];
    if (startInterfaceTour) {
      await widget.storage.beginInterfaceTour();
    } else {
      await Future.wait([
        widget.storage.saveData(data),
        widget.storage.saveCards(cards),
        widget.storage.setOnboardingCompleted(),
      ]);
    }
    if (mounted) {
      setState(() {
        _initialData = data;
        _initialCards = cards;
        _onboardingCompleted = true;
        _startInterfaceTour = startInterfaceTour;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Coinly',
      locale: Locale(_language == AppLanguage.english ? 'en' : 'ru'),
      supportedLocales: const [Locale('ru'), Locale('en')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      debugShowCheckedModeBanner: false,
      theme: _coinlyTheme(_dark),
      themeAnimationDuration: Duration.zero,
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: _systemBars(_dark),
        child: Stack(
          fit: StackFit.expand,
          children: [
            RepaintBoundary(key: _themeBoundary, child: child),
            if (_previousFrame case final frame?)
              IgnorePointer(
                child: CustomPaint(
                  painter: _ThemeRevealPainter(frame, _themeOrigin, _reveal),
                ),
              ),
          ],
        ),
      ),
      home: _showLaunchSplash
          ? const LaunchSplashPage()
          : !_onboardingCompleted
              ? OnboardingPage(
                  language: _language,
                  onLanguageChanged: _setLanguage,
                  onComplete: _completeOnboarding,
                )
              : _unlocked
                  ? CoinlyHome(
                      key: ValueKey(_restoreGeneration),
                      dark: _dark,
                      storage: widget.storage,
                      initialData: _initialData,
                      initialCards: _initialCards,
                      onThemeChanged: _toggleTheme,
                      onBackupRestored: _applyRestoredBackup,
                      hasPin: _hasPin,
                      biometricsEnabled: _biometricsEnabled,
                      onSetPin: _setPin,
                      onVerifyPin: _verifyPin,
                      onPinLockRemaining: _pinLockRemaining,
                      onRemovePin: _removePin,
                      onEnableBiometrics: _enableBiometrics,
                      onSetBiometricsEnabled: _setBiometricsEnabled,
                      lockDelay: _lockDelay,
                      onLockDelayChanged: _setLockDelay,
                      startInterfaceTour: _startInterfaceTour,
                      onTourCompleted: (empty) => setState(() {
                        _startInterfaceTour = false;
                        _initialData = empty;
                        _initialCards = [];
                      }),
                      language: _language,
                      onLanguageChanged: _setLanguage,
                    )
                  : PinGate(
                      hasPin: _hasPin,
                      onSetPin: _setPin,
                      onUnlock: _unlock,
                      biometricsEnabled: _biometricsEnabled,
                      onBiometricUnlock: _unlockWithBiometrics,
                      onLockRemaining: _pinLockRemaining,
                    ),
    );
  }
}

class CoinlyHome extends StatefulWidget {
  const CoinlyHome({
    super.key,
    required this.dark,
    required this.storage,
    required this.initialData,
    required this.initialCards,
    required this.onThemeChanged,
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
    required this.startInterfaceTour,
    this.onTourCompleted,
    required this.language,
    required this.onLanguageChanged,
    this.onBackupRestored,
  });
  final bool dark;
  final AppStorage storage;
  final AppData? initialData;
  final List<CardDetails>? initialCards;
  final ValueChanged<Offset> onThemeChanged;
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
  final bool startInterfaceTour;
  final ValueChanged<AppData>? onTourCompleted;
  final AppLanguage language;
  final Future<void> Function(AppLanguage language) onLanguageChanged;
  final Future<void> Function(AppData, List<CardDetails>)? onBackupRestored;

  @override
  State<CoinlyHome> createState() => _CoinlyHomeState();
}

class _CoinlyHomeState extends State<CoinlyHome> {
  int _tab = 0;
  final _visitedTabs = {0};
  DateTime? _firstBackPressAt;
  late List<MoneyTransaction> _transactions;
  late double _balance;
  late List<BudgetAccount> _accounts;
  late List<FinanceCategory> _categories;
  late List<CardDetails> _cards;
  late List<SavingsGoal> _goals;
  late List<QuickExpense> _quickExpenses;
  late String _currency;
  final _dashboardScrollController = ScrollController();
  Future<void> _saveQueue = Future.value();
  var _tourActive = false;
  var _tourCompleting = false;
  var _tourStep = 0;
  var _tourStepReady = false;
  final _tourBalanceKey = GlobalKey();
  final _tourAccountsKey = GlobalKey();
  final _tourActionsKey = GlobalKey();
  final _tourTransactionKey = GlobalKey();
  Rect? _tourTarget;

  @override
  void initState() {
    super.initState();
    final data = widget.initialData ?? AppData.empty();
    _transactions = data.transactions;
    _accounts = data.accounts;
    _balance = 0;
    _syncBalance();
    _categories = List.of(data.categories);
    _goals = data.goals;
    _quickExpenses = List.of(data.quickExpenses);
    _currency = data.currency;
    _displayCurrency = _currency;
    _cards = [...?widget.initialCards];
    _tourActive = widget.startInterfaceTour;
    if (!_tourActive &&
        (widget.initialData == null || widget.initialCards == null)) {
      _persist();
    }
    if (_tourActive) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _activateTourStep(0));
    }
    _pendingWidgetAction.addListener(_handleWidgetAction);
    // A widget tap arrives before the app is resumed; handle it after the
    // resume and its PIN check have been applied.
    _lifecycleListener = AppLifecycleListener(
      onResume: () => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (_lastWidgetUpdate case final previous?) {
          if (!_sameMonth(previous, DateTime.now())) _syncWidgets();
        }
        _handleWidgetAction();
      }),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _handleWidgetAction());
    _loadWidgetPreference();
  }

  @override
  void didUpdateWidget(covariant CoinlyHome oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.hasPin != widget.hasPin ||
        oldWidget.language != widget.language) {
      _syncWidgets();
    }
  }

  @override
  void dispose() {
    _pendingWidgetAction.removeListener(_handleWidgetAction);
    _lifecycleListener.dispose();
    _dashboardScrollController.dispose();
    super.dispose();
  }

  late final AppLifecycleListener _lifecycleListener;
  bool? _widgetHidePreference;
  bool _widgetPreferencesLoaded = false;
  DateTime? _lastWidgetUpdate;

  /// Amounts on the home screen are hidden by default when a PIN is set.
  bool get _widgetAmountsHidden => _widgetHidePreference ?? widget.hasPin;

  Future<void> _loadWidgetPreference() async {
    final preference = await widget.storage.widgetAmountsHidden();
    final (reminderEnabled, reminderMinutes) =
        await widget.storage.reminderSettings();
    if (!mounted) return;
    setState(() {
      _widgetHidePreference = preference;
      _widgetPreferencesLoaded = true;
      _reminderEnabled = reminderEnabled;
      _reminderMinutes = reminderMinutes;
    });
    _syncWidgets();
  }

  var _reminderEnabled = false;
  var _reminderMinutes = _defaultReminderMinutes;

  /// Returns false when the notification permission was refused.
  Future<bool> _setReminder(bool enabled, int minutes) async {
    if (enabled && !await DailyReminder.requestPermission()) return false;
    if (!mounted) return false;
    setState(() {
      _reminderEnabled = enabled;
      _reminderMinutes = minutes;
    });
    await widget.storage.saveReminderSettings(enabled, minutes);
    _rescheduleReminder();
    return true;
  }

  void _rescheduleReminder() {
    if (_tourActive) return;
    unawaited(DailyReminder.reschedule(
      enabled: _reminderEnabled,
      minutes: _reminderMinutes,
      transactions: List.of(_transactions),
    ));
  }

  Future<void> _setWidgetAmountsHidden(bool hidden) async {
    setState(() => _widgetHidePreference = hidden);
    await widget.storage.setWidgetAmountsHidden(hidden);
    _syncWidgets();
  }

  void _syncWidgets() {
    // The guided tour runs on sample data that must not reach the widgets.
    if (_tourActive || !_widgetPreferencesLoaded) return;
    final now = DateTime.now();
    _lastWidgetUpdate = now;
    if (_reminderEnabled) _rescheduleReminder();
    unawaited(syncHomeWidgets(homeWidgetSnapshot(
      transactions: _transactions,
      categories: _categories,
      balance: _balance,
      currency: _currency,
      hideAmounts: _widgetAmountsHidden,
      now: now,
    )));
  }

  void _handleWidgetAction() {
    final action = _pendingWidgetAction.value;
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    if (action == null ||
        !mounted ||
        _tourActive ||
        (lifecycle != null && lifecycle != AppLifecycleState.resumed)) {
      return;
    }
    _pendingWidgetAction.value = null;
    // Close anything open on top of the home screen first.
    Navigator.of(context).popUntil((route) => route.isFirst);
    if (_tab != 0) setState(() => _tab = 0);
    _addTransaction(action);
  }

  Future<void> _persist() async {
    _syncBalance();
    _syncWidgets();
    final dataSnapshot = _dataSnapshot().toJson();
    final cardsSnapshot = _cards.map((card) => card.toJson()).toList();
    await _enqueueStorageWrite(() async {
      await Future.wait([
        widget.storage.saveData(AppData.fromJson(dataSnapshot)),
        widget.storage.saveCards(
            cardsSnapshot.map((card) => CardDetails.fromJson(card)).toList()),
      ]);
    });
  }

  Future<void> _enqueueStorageWrite(Future<void> Function() write) {
    final nextSave = _saveQueue.catchError((_) {}).then((_) => write());
    _saveQueue = nextSave;
    return nextSave;
  }

  Future<void> _showCreateFirstAccountPrompt() async {
    final shouldOpenAccounts = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 26, 24, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const _OptionIcon(
                  icon: Icons.account_balance_wallet_outlined,
                  color: _iris,
                  size: 50,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Сначала создайте счёт',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Он нужен, чтобы учитывать доходы, расходы и переводы.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                      height: 1.35),
                ),
                const SizedBox(height: 22),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton.icon(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    icon: const _CoinlyIcon(Icons.add_rounded),
                    label: const Text('Создать счёт'),
                  ),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: const Text('Позже'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (shouldOpenAccounts == true && mounted) await _addAccount();
  }

  Future<void> _addTransaction([
    TransactionKind initial = TransactionKind.expense,
    BudgetAccount? initialAccount,
    XFile? receiptPhoto,
  ]) async {
    if (_accounts.isEmpty) {
      await _showCreateFirstAccountPrompt();
      return;
    }
    final result = await _showCoinlySheet<TransactionEditorResult>(
      context,
      (_) => AddTransactionSheet(
        initial: initial,
        initialAccount: initialAccount,
        receiptPhoto: receiptPhoto,
        accounts: _accounts,
        categories: _categories,
      ),
      scrollContent: false,
    );
    final created = result?.transaction;
    if (created == null || !mounted) return;
    await _recordTransaction(created);
  }

  bool _openingReceipt = false;

  Future<void> _scanReceiptFromHeader() async {
    if (_openingReceipt) return;
    if (_accounts.isEmpty) {
      await _showCreateFirstAccountPrompt();
      return;
    }
    _openingReceipt = true;
    try {
      final photo = await _pickReceiptPhoto(context);
      if (mounted && photo != null) {
        await _addTransaction(TransactionKind.expense, null, photo);
      }
    } on PlatformException {
      if (mounted) _showNotice(context, _receiptPhotoError);
    } finally {
      _openingReceipt = false;
    }
  }

  Future<void> _recordTransaction(MoneyTransaction transaction) async {
    setState(() {
      _transactions.insert(0, transaction);
      _applyTransaction(transaction);
    });
    await _persist();
  }

  void _openDebts(DebtDirection direction) {
    Navigator.of(context).push(AppPageRoute<void>(
      builder: (_) => _DebtsPage(
        direction: direction,
        transactions: _transactions,
        onAdd: _addDebtEntry,
        onRemove: _removeDebtEntry,
      ),
    ));
  }

  Future<void> _addDebtEntry(BuildContext page, DebtDirection direction,
      {String? person, bool returning = false}) async {
    final remaining = returning
        ? _debtGroups(_transactions, direction)[person?.toLowerCase()]?.cents
        : null;
    if (returning && (remaining == null || remaining <= 0)) return;
    final entry = await _showCoinlySheet<MoneyTransaction>(
      page,
      (_) => _DebtForm(
        direction: direction,
        person: person,
        remaining: remaining,
        accounts: _accounts,
      ),
    );
    if (!mounted || entry == null) return;
    final debt = entry.debt!;
    final current = _debtGroups(_transactions, direction)[debt.key];
    if (debt.cents < 0 && (current?.cents ?? 0) + debt.cents < 0) {
      if (page.mounted) _showNotice(page, 'Возврат превышает остаток долга');
      return;
    }
    await _recordTransaction(entry);
  }

  Future<void> _removeDebtEntry(
      BuildContext page, MoneyTransaction entry) async {
    final confirmed = await _confirmCoinlyAction(
      page,
      title: 'Удалить запись о долге?',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      destructive: true,
    );
    if (confirmed != true || !mounted || !_transactions.contains(entry)) return;
    final debt = entry.debt;
    if (debt != null) {
      final group = _debtGroups(_transactions, debt.direction)[debt.key]!;
      if (group.cents - debt.cents < 0) {
        if (page.mounted) {
          _showNotice(page, 'Удалите связанные возвраты перед этой записью');
        }
        return;
      }
    }
    setState(() {
      _transactions.remove(entry);
      _applyTransaction(entry, reverse: true);
    });
    await _persist();
  }

  Future<void> _openQuickExpense({
    QuickExpense? template,
    bool confirm = false,
  }) async {
    if (_accounts.isEmpty && template == null) {
      await _showCreateFirstAccountPrompt();
      return;
    }
    final category = template == null
        ? null
        : _categories
            .where((item) => item.name == template.category)
            .firstOrNull;
    final confirming = confirm &&
        _accountByName(template?.account) != null &&
        category != null;
    final result = await _showCoinlySheet<Object>(
      context,
      (_) => _QuickExpenseForm(
        template: template,
        confirming: confirming,
        accounts: _accounts,
        categories: _categories,
      ),
    );
    if (!mounted || result == null) return;
    if (result == _QuickExpenseAction.edit) {
      await _openQuickExpense(template: template);
      return;
    }
    if (result == _QuickExpenseAction.delete) {
      setState(() => _quickExpenses.remove(template));
      await _persist();
      return;
    }
    if (result is! QuickExpense) return;
    if (confirming) {
      final date = DateTime.now();
      await _recordTransaction(MoneyTransaction(
        result.name,
        '${result.account} · ${_operationDateLabel(date)}',
        -result.amount,
        category.icon,
        category.color,
        kind: TransactionKind.expense,
        account: result.account,
        category: category.name,
        date: date,
      ));
      return;
    }
    setState(() {
      final index = template == null ? -1 : _quickExpenses.indexOf(template);
      if (index == -1) {
        _quickExpenses.add(result);
      } else {
        _quickExpenses[index] = result;
      }
    });
    await _persist();
  }

  Future<void> _editTransaction(MoneyTransaction transaction) async {
    if (transaction.kind == TransactionKind.debt) {
      await _removeDebtEntry(context, transaction);
      return;
    }
    if (transaction.kind == TransactionKind.savings) {
      await _cancelGoalDeposit(transaction);
      return;
    }
    if (_accounts.isEmpty) {
      await _showCreateFirstAccountPrompt();
      if (!mounted ||
          _accounts.isEmpty ||
          !_transactions.contains(transaction)) {
        return;
      }
    }
    final result = await _showCoinlySheet<TransactionEditorResult>(
      context,
      (_) => AddTransactionSheet(
        initial: transaction.kind,
        accounts: _accounts,
        categories: _categories,
        transaction: transaction,
      ),
      scrollContent: false,
    );
    if (result == null) return;
    if (!mounted) return;
    if (result.deleteRequested) {
      final confirmed = await _confirmCoinlyAction(
        context,
        title: 'Удалить операцию?',
        description: 'Это действие нельзя отменить.',
        confirmLabel: 'Удалить',
        icon: Icons.delete_outline_rounded,
        destructive: true,
      );
      if (confirmed != true ||
          !mounted ||
          !_transactions.contains(transaction)) {
        return;
      }
      setState(() {
        _applyTransaction(transaction, reverse: true);
        _transactions.remove(transaction);
      });
      await _persist();
      return;
    }
    final updated = result.transaction;
    if (updated == null) return;
    final index = _transactions.indexOf(transaction);
    if (index < 0) return;
    setState(() {
      _applyTransaction(transaction, reverse: true);
      _transactions[index] = updated;
      _applyTransaction(updated);
    });
    await _persist();
  }

  void _applyTransaction(MoneyTransaction transaction, {bool reverse = false}) {
    final multiplier = reverse ? -1 : 1;
    for (final delta in _transactionAccountDeltas(transaction).entries) {
      _accountByName(delta.key)?.balance += delta.value * multiplier;
    }
    _syncBalance();
  }

  void _syncBalance() {
    _balance = _accounts.fold<double>(
      0,
      (total, account) => total + account.balance,
    );
  }

  BudgetAccount? _accountByName(String? name) {
    for (final account in _accounts) {
      if (account.name == name) return account;
    }
    return null;
  }

  Future<void> _addAccount() async {
    final created = await _showCoinlySheet<BudgetAccount>(
      context,
      (_) => AddAccountSheet(
        existingNames: _accounts.map((account) => account.name).toList(),
      ),
    );
    if (created != null && mounted) {
      setState(() {
        _accounts.add(created);
        _syncBalance();
      });
      await _persist();
    }
  }

  Future<void> _editAccount(BudgetAccount account) async {
    final updated = await _showCoinlySheet<AccountEditResult>(
      context,
      (_) => EditAccountSheet(
        account: account,
        existingNames: _accounts.map((item) => item.name).toList(),
      ),
    );
    if (updated == null || !mounted) return;
    if (updated.deleteRequested) {
      await _deleteAccount(account);
      return;
    }
    setState(() {
      final previousName = account.name;
      account.name = updated.name;
      account.balance = updated.balance;
      _renameAccountReferences(previousName, updated.name);
      _syncBalance();
    });
    await _persist();
  }

  Future<void> _deleteAccount(BudgetAccount account) async {
    final linkedTransactions = _transactions
        .where((item) =>
            item.kind != TransactionKind.debt &&
            (item.account == account.name || item.fromAccount == account.name))
        .toList();
    final description =
        _tr('Счёт «{name}» будет удалён.').replaceAll('{name}', account.name);
    final linked = _tr(
      'Связанные операции будут удалены: {count}. Это действие нельзя отменить.',
    ).replaceAll('{count}', '${linkedTransactions.length}');
    final confirmed = await _confirmCoinlyAction(
      context,
      title: 'Удалить счёт?',
      description:
          linkedTransactions.isEmpty ? description : '$description $linked',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      destructive: true,
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _accounts.remove(account);
      _replaceQuickExpenseAccount(account.name, null);
      _transactions.removeWhere((item) =>
          item.kind != TransactionKind.debt &&
          (item.account == account.name || item.fromAccount == account.name));
      for (var index = 0; index < _transactions.length; index++) {
        final item = _transactions[index];
        if (item.kind == TransactionKind.debt && item.account == account.name) {
          _transactions[index] = item.copyWith(
            clearAccount: true,
            amount: 0,
            subtitle: _operationDateLabel(_dateOf(item)),
          );
        }
      }
      _syncBalance();
    });
    await _persist();
    if (mounted) _showNotice(context, 'Счёт удалён');
  }

  void _renameAccountReferences(String previousName, String updatedName) {
    if (previousName == updatedName) return;
    _replaceQuickExpenseAccount(previousName, updatedName);
    for (var index = 0; index < _transactions.length; index++) {
      final transaction = _transactions[index];
      if (transaction.account != previousName &&
          transaction.fromAccount != previousName) {
        continue;
      }
      final accountName = transaction.account == previousName
          ? updatedName
          : transaction.account;
      final sourceName = transaction.fromAccount == previousName
          ? updatedName
          : transaction.fromAccount;
      final subtitle = transaction.kind == TransactionKind.transfer
          ? '${sourceName ?? ''} → ${accountName ?? ''}'
          : accountName == null
              ? transaction.subtitle
              : '$accountName · ${_operationDateLabel(_dateOf(transaction))}';
      _transactions[index] = transaction.copyWith(
        subtitle: subtitle,
        account: accountName,
        fromAccount: sourceName,
      );
    }
  }

  void _replaceQuickExpenseAccount(String previousName, String? updatedName) {
    _quickExpenses = [
      for (final item in _quickExpenses)
        if (item.account == previousName)
          QuickExpense(item.name, item.amount, updatedName, item.category)
        else
          item,
    ];
  }

  void _renameCategoryReferences(String previousName, String updatedName) {
    final renamed =
        renameCategoryInTransactions(_transactions, previousName, updatedName);
    // Update in place: open pages keep a reference to this list.
    setState(() {
      _transactions.setAll(0, renamed);
      _quickExpenses = [
        for (final item in _quickExpenses)
          if (item.category == previousName)
            QuickExpense(item.name, item.amount, item.account, updatedName)
          else
            item,
      ];
    });
  }

  Future<void> _addCard() async {
    final card = await _showCoinlySheet<CardDetails>(
        context, (_) => const CardDetailsFormSheet());
    if (card != null && mounted) {
      setState(() => _cards.add(card));
      await _persist();
    }
  }

  Future<void> _editCard(CardDetails card) async {
    final updated = await _showCoinlySheet<CardDetails>(
        context, (_) => CardDetailsFormSheet(card: card));
    if (updated == null || !mounted) return;
    setState(() {
      card.title = updated.title;
      card.bank = updated.bank;
      card.currency = updated.currency;
      card.number = updated.number;
      card.expiry = updated.expiry;
    });
    await _persist();
  }

  Future<void> _copyCardNumber(CardDetails card) async {
    if (!card.hasFullNumber) {
      _showNotice(context, 'Добавьте полный номер карты в реквизитах');
      return;
    }
    final confirmed = await _confirmCoinlyAction(
      context,
      title: 'Скопировать номер карты?',
      description:
          'Номер попадёт в системный буфер обмена и будет очищен через 30 секунд.',
      confirmLabel: 'Скопировать',
      icon: Icons.content_copy_rounded,
    );
    if (confirmed != true) return;
    final number = card.number;
    await Clipboard.setData(ClipboardData(text: number));
    if (mounted) _showNotice(context, 'Номер карты скопирован');
    Future<void>.delayed(const Duration(seconds: 30), () async {
      try {
        final current = await Clipboard.getData(Clipboard.kTextPlain);
        if (current?.text == number) {
          await Clipboard.setData(const ClipboardData(text: ''));
        }
      } catch (_) {
        // Clipboard cleanup must not affect the card screen.
      }
    });
  }

  Future<void> _deleteCard(CardDetails card) async {
    final confirmed = await _confirmCoinlyAction(
      context,
      title: 'Удалить реквизиты карты?',
      confirmLabel: 'Удалить',
      icon: Icons.delete_outline_rounded,
      destructive: true,
    );
    if (!mounted || confirmed != true || !_cards.contains(card)) return;
    setState(() => _cards.remove(card));
    await _persist();
  }

  Future<void> _addGoal() async {
    final goal = await _showCoinlySheet<SavingsGoal>(
      context,
      (_) => SavingsGoalSheet(existingNames: _goals.map((goal) => goal.name)),
    );
    if (goal == null || !mounted) return;
    setState(() => _goals.add(goal));
    await _persist();
  }

  Future<void> _editGoal(SavingsGoal goal) async {
    final ambiguous = _goals.where((item) => item.name == goal.name).length > 1;
    final deposits = _transactions.where((item) =>
        item.kind == TransactionKind.savings && item.goal == goal.name);
    final updated = await _showCoinlySheet<SavingsGoal>(
      context,
      (_) => SavingsGoalSheet(
        goal: goal,
        existingNames:
            _goals.where((item) => item != goal).map((item) => item.name),
        minimumSaved: ambiguous
            ? 0
            : deposits.fold<double>(0, (sum, item) => sum + item.amount.abs()),
      ),
    );
    if (updated == null || !mounted) return;
    if (ambiguous && updated.name != goal.name && deposits.isNotEmpty) {
      _showNotice(context, 'Сначала отмените пополнения одноимённых целей');
      return;
    }
    setState(() {
      final renamed =
          renameGoalInTransactions(_transactions, goal.name, updated.name);
      _transactions.setAll(0, renamed);
      goal.name = updated.name;
      goal.target = updated.target;
      goal.saved = updated.saved;
      goal.color = updated.color;
    });
    await _persist();
  }

  Future<void> _depositToGoal(SavingsGoal goal) async {
    if (_accounts.isEmpty) {
      await _showCreateFirstAccountPrompt();
      return;
    }
    final deposit = await _showCoinlySheet<GoalDeposit>(
      context,
      (_) => GoalDepositSheet(
        goal: goal,
        accounts: _accounts,
      ),
    );
    if (deposit == null || !mounted) return;
    final transaction = goalDepositTransaction(goal, deposit, DateTime.now());
    setState(() {
      _transactions.insert(0, transaction);
      _applyTransaction(transaction);
      goal.saved += deposit.amount;
    });
    await _persist();
    if (mounted) {
      _showNotice(
        context,
        _appLanguage == AppLanguage.english
            ? 'Saved for “${goal.name}”'
            : 'Отложено в цель «${goal.name}»',
      );
    }
  }

  /// Deposits into savings goals are not edited in the operation form:
  /// they can only be cancelled, returning the money to the account.
  Future<void> _cancelGoalDeposit(MoneyTransaction transaction) async {
    final candidates =
        _goals.where((goal) => goal.name == transaction.goal).toList();
    final amount = transaction.amount.abs();
    bool canReverse(SavingsGoal goal) =>
        (goal.saved * 100).round() >= (amount * 100).round();
    if (_accountByName(transaction.account) == null ||
        !candidates.any(canReverse)) {
      _showNotice(
          context, 'Для отмены нужен исходный счёт и достаточная сумма в цели');
      return;
    }
    final goal = candidates.length == 1
        ? candidates.single
        : await _showCoinlySheet<SavingsGoal>(
            context,
            (sheetContext) => Column(
              children: [
                const _SheetHeading(
                    title: 'Выберите цель для отмены пополнения',
                    icon: Icons.savings_outlined),
                for (final item in candidates)
                  ListTile(
                    enabled: canReverse(item),
                    title: material.Text(item.name),
                    subtitle: MoneyText(
                        '${_money(item.saved)} / ${_money(item.target)}'),
                    leading: _OptionIcon(
                        icon: Icons.savings_outlined, color: item.color),
                    onTap: () => Navigator.pop(sheetContext, item),
                  ),
              ],
            ),
          );
    if (goal == null || !mounted) return;
    final confirmed = await _confirmCoinlyAction(
      context,
      title: 'Отменить пополнение цели?',
      description: _appLanguage == AppLanguage.english
          ? 'The amount returns to “${transaction.account ?? ''}” and is removed from the goal “${transaction.goal ?? ''}”.'
          : 'Сумма вернётся на счёт «${transaction.account ?? ''}» и уменьшит накопленное в цели «${transaction.goal ?? ''}».',
      confirmLabel: 'Отменить пополнение',
      icon: Icons.undo_rounded,
      destructive: true,
    );
    if (confirmed != true ||
        !mounted ||
        !_transactions.contains(transaction) ||
        !_goals.contains(goal) ||
        !canReverse(goal) ||
        _accountByName(transaction.account) == null) {
      return;
    }
    setState(() {
      _applyTransaction(transaction, reverse: true);
      _transactions.remove(transaction);
      goal.saved = ((goal.saved * 100).round() - (amount * 100).round()) / 100;
    });
    await _persist();
  }

  Future<void> _activateTourStep(int step) async {
    if (!mounted) return;
    setState(() {
      _tourStep = step;
      _tourStepReady = false;
      _tourTarget = null;
    });
    final key = switch (step) {
      0 => _tourBalanceKey,
      1 => _tourAccountsKey,
      2 => _tourActionsKey,
      4 || 5 => _tourTransactionKey,
      _ => null,
    };
    if (key == null) return;

    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || !_tourActive || _tourStep != step) return;
    final targetContext = key.currentContext;
    if (targetContext != null && targetContext.mounted) {
      await Scrollable.ensureVisible(
        targetContext,
        duration:
            _motionDuration(targetContext, const Duration(milliseconds: 260)),
        curve: _motionCurve,
        alignment: .28,
      );
    }
    if (!mounted || !_tourActive || _tourStep != step) return;
    final box = key.currentContext?.findRenderObject();
    final root = context.findRenderObject();
    setState(() {
      if (box is RenderBox && box.hasSize && root is RenderBox) {
        _tourTarget = box.localToGlobal(Offset.zero, ancestor: root) & box.size;
      }
      _tourStepReady = true;
    });
  }

  void _advanceTour() {
    if (!_tourStepReady || _tourCompleting) return;
    switch (_tourStep) {
      case 0:
      case 1:
      case 2:
      case 4:
        _activateTourStep(_tourStep + 1);
        return;
      case 5:
        _completeInterfaceTour();
        return;
    }
  }

  void _changeTab(int value) {
    if (_tab == value || (_tourActive && !(_tourStep == 3 && value == 1))) {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _tab = value;
      _visitedTabs.add(value);
    });
    if (_tourActive) _activateTourStep(4);
  }

  void _onPopInvoked(bool didPop, Object? result) {
    if (didPop || _tourCompleting) return;
    if (_tab != 0) {
      _firstBackPressAt = null;
      setState(() => _tab = 0);
      if (_tourActive) _activateTourStep(3);
      return;
    }
    final now = DateTime.now();
    if (_firstBackPressAt != null &&
        now.difference(_firstBackPressAt!) < const Duration(seconds: 2)) {
      SystemNavigator.pop();
      return;
    }
    _firstBackPressAt = now;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Нажмите ещё раз, чтобы выйти'),
          duration: Duration(seconds: 2),
        ),
      );
  }

  Future<void> _completeInterfaceTour() async {
    if (_tourCompleting) return;
    setState(() => _tourCompleting = true);
    final understood = await _confirmCoinlyAction(
      context,
      title: 'Всё понятно?',
      description:
          'Тестовые данные будут удалены, и можно будет начать вести свои финансы.',
      confirmLabel: 'Понятно',
      cancelLabel: 'Пройти заново',
      icon: Icons.check_circle_outline_rounded,
      dismissible: false,
    );
    if (!mounted) return;
    if (understood != true) {
      setState(() {
        _tab = 0;
        _tourCompleting = false;
      });
      _activateTourStep(0);
      return;
    }

    final empty = AppData.empty(currency: _currency);
    try {
      await _enqueueStorageWrite(() async {
        await widget.storage.clearFinancialData(empty);
        await widget.storage.completeInterfaceTour();
      });
    } catch (_) {
      if (mounted) {
        setState(() => _tourCompleting = false);
        _showNotice(context, 'Не удалось сохранить данные');
      }
      return;
    }
    if (!mounted) return;
    widget.onTourCompleted?.call(empty);
    setState(() {
      _transactions = empty.transactions;
      _accounts = empty.accounts;
      _categories = empty.categories;
      _goals = empty.goals;
      _quickExpenses = [];
      _cards = [];
      _tab = 0;
      _visitedTabs.removeWhere((index) => index != 0);
      _tourActive = false;
      _tourCompleting = false;
      _syncBalance();
    });
    _syncWidgets();
    // A widget tap made during the tour waits until it is over.
    _handleWidgetAction();
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      DashboardPage(
        balance: _balance,
        transactions: _transactions,
        accounts: _accounts,
        goals: _goals,
        quickExpenses: _tourActive ? const [] : _quickExpenses,
        categories: _categories,
        onOpenDebts: _openDebts,
        scrollController: _dashboardScrollController,
        tourBalanceKey: _tourActive ? _tourBalanceKey : null,
        tourAccountsKey: _tourActive ? _tourAccountsKey : null,
        tourActionsKey: _tourActive ? _tourActionsKey : null,
        onAdd: _addTransaction,
        onAccountTap: (account) =>
            _addTransaction(TransactionKind.expense, account),
        onAddQuickExpense: _openQuickExpense,
        onRunQuickExpense: (item) =>
            _openQuickExpense(template: item, confirm: true),
        onAddGoal: _addGoal,
        onEditGoal: _editGoal,
        onDepositGoal: _depositToGoal,
        onShowAll: () => _changeTab(1),
        onShowAccounts: () => _changeTab(2),
        onCreateFirstAccount: _addAccount,
        onEditTransaction: _editTransaction,
        onSettings: _openSettings,
        onScanReceipt:
            _supportsReceiptScan(context) ? _scanReceiptFromHeader : null,
      ),
      TransactionsPage(
        tourTransactionKey: _tourActive ? _tourTransactionKey : null,
        transactions: _transactions.where((item) => item.movesMoney).toList(),
        onEdit: _editTransaction,
        categories: _categoriesWithHistory(_categories, _transactions),
        accounts: _accounts,
      ),
      AccountsPage(
          accounts: _accounts,
          cards: _cards,
          onAdd: _addAccount,
          onEdit: _editAccount,
          onAddCard: _addCard,
          onEditCard: _editCard,
          onDeleteCard: _deleteCard,
          onCopyCardNumber: _copyCardNumber),
      CategoriesPage(
        categories: _categories,
        onChanged: _persist,
        onRenamed: _renameCategoryReferences,
        transactions: _transactions,
        onEditTransaction: _editTransaction,
      ),
      AnalyticsPage(
        transactions: _transactions,
        accountNames: _accounts.map((account) => account.name).toSet(),
        balance: _balance,
        categories: _categories,
        onEditTransaction: _editTransaction,
      ),
    ];
    return PopScope<Object?>(
      canPop: false,
      onPopInvokedWithResult: _onPopInvoked,
      child: Stack(children: [
        Scaffold(
          extendBody: !_tourActive,
          body: Stack(
            fit: StackFit.expand,
            children: [
              SafeArea(
                bottom: false,
                child: ExcludeSemantics(
                  excluding: _tourActive,
                  child: IndexedStack(
                    index: _tab,
                    sizing: StackFit.expand,
                    children: [
                      for (final (index, page) in pages.indexed)
                        if (_visitedTabs.contains(index))
                          TickerMode(
                            enabled: index == _tab,
                            child: ExcludeFocus(
                              excluding: index != _tab || _tourActive,
                              child: RepaintBoundary(child: page),
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                    ],
                  ),
                ),
              ),
              if (_tourActive && !_tourCompleting)
                _InterfaceTourOverlay(
                  step: _tourStep,
                  ready: _tourStepReady,
                  target: _tourTarget,
                  onAdvance: _advanceTour,
                ),
            ],
          ),
          bottomNavigationBar: RepaintBoundary(
            child: _NavBar(
              index: _tab,
              onChanged: _changeTab,
              highlightedIndex: _tourActive && _tourStep == 3 ? 1 : null,
            ),
          ),
        ),
        if (_tourCompleting)
          const Positioned.fill(child: ModalBarrier(dismissible: false)),
      ]),
    );
  }

  Future<void> _openSettings() async {
    await Navigator.of(context).push(AppPageRoute<void>(
      builder: (_) => SettingsPage(
        hasPin: widget.hasPin,
        biometricsEnabled: widget.biometricsEnabled,
        onSetPin: widget.onSetPin,
        onVerifyPin: widget.onVerifyPin,
        onPinLockRemaining: widget.onPinLockRemaining,
        onRemovePin: widget.onRemovePin,
        onEnableBiometrics: widget.onEnableBiometrics,
        onSetBiometricsEnabled: widget.onSetBiometricsEnabled,
        lockDelay: widget.lockDelay,
        onLockDelayChanged: widget.onLockDelayChanged,
        onExportData: _exportData,
        onShareTransactions: _shareTransactions,
        onImportData: _importData,
        currency: _currency,
        onCurrencyChanged: _changeCurrency,
        language: widget.language,
        onLanguageChanged: widget.onLanguageChanged,
        onClearData: _clearData,
        onThemeChanged: widget.onThemeChanged,
        widgetAmountsHidden: _widgetAmountsHidden,
        onWidgetAmountsHiddenChanged: _setWidgetAmountsHidden,
        reminderEnabled: _reminderEnabled,
        reminderMinutes: _reminderMinutes,
        onReminderChanged: _setReminder,
      ),
    ));
    if (mounted) setState(() {});
  }

  AppData _dataSnapshot() => AppData(
        transactions: _transactions,
        balance: _balance,
        accounts: _accounts,
        categories: _categories,
        goals: _goals,
        quickExpenses: _quickExpenses,
        currency: _currency,
      );

  Future<void> _exportData() async {
    try {
      final choice = await _showBackupPasswordSheet(context, creating: true);
      if (choice == null || !mounted) return;
      final password = choice.password;
      final now = DateTime.now();
      final fileName =
          'coinly-${password == null ? 'plain' : 'backup'}-${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}.json';
      final Uint8List bytes;
      if (password == null) {
        bytes = await CoinlyBackup.exportPlain(_dataSnapshot(), now);
      } else {
        final settings = await widget.storage.backupSettings(dark: widget.dark);
        if (!mounted) return;
        bytes = await CoinlyBackup.encrypt({
          'createdAt': now.toIso8601String(),
          'data': _dataSnapshot().toJson(),
          'cards': _cards.map((card) => card.toJson()).toList(),
          'settings': settings,
        }, password);
      }
      if (!mounted) return;
      final target = await FilePicker.saveFile(
        dialogTitle: _tr('Куда сохранить резервную копию?'),
        fileName: fileName,
        bytes: bytes,
        mimeType: 'application/json',
        allowedExtensions: const ['json'],
      );
      if (target != null && mounted) {
        _showNotice(context, 'Резервная копия сохранена');
      }
    } on FormatException catch (error) {
      if (mounted) {
        _showNotice(
            context,
            error.message == 'Backup is too large'
                ? 'Файл слишком большой'
                : 'Не удалось экспортировать данные');
      }
    } catch (_) {
      if (mounted) _showNotice(context, 'Не удалось экспортировать данные');
    }
  }

  Future<void> _shareTransactions() async {
    final format = await showDialog<_TransactionExportFormat>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Поделиться операциями'),
        children: _TransactionExportFormat.values
            .map((format) => SimpleDialogOption(
                  onPressed: () => Navigator.pop(context, format),
                  child: Text(format.label),
                ))
            .toList(),
      ),
    );
    if (format == null || !mounted) return;

    try {
      final now = DateTime.now();
      final date =
          '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
      final fileName = 'coinly-operations-$date.${format.extension}';
      await SharePlus.instance.share(ShareParams(
        title: _tr('Операции Coinly'),
        text: _tr('Операции Coinly в формате {format}')
            .replaceAll('{format}', format.label),
        files: [
          XFile.fromData(
            Uint8List.fromList(utf8.encode(_transactionsExportText(format))),
            mimeType: format.mimeType,
          ),
        ],
        fileNameOverrides: [fileName],
      ));
    } catch (_) {
      if (mounted) _showNotice(context, 'Не удалось поделиться операциями');
    }
  }

  String _transactionsExportText(_TransactionExportFormat format) {
    final transactions = _transactions.where((item) => item.movesMoney).toList()
      ..sort((left, right) => _dateOf(right).compareTo(_dateOf(left)));
    return switch (format) {
      _TransactionExportFormat.csv => _transactionsAsCsv(transactions),
      _TransactionExportFormat.txt => _transactionsAsText(transactions),
      _TransactionExportFormat.md => _transactionsAsMarkdown(transactions),
    };
  }

  String _transactionType(MoneyTransaction transaction) =>
      switch (transaction.kind) {
        TransactionKind.income => 'Доход',
        TransactionKind.expense => 'Расход',
        TransactionKind.transfer => 'Перевод',
        TransactionKind.savings => 'Накопление',
        TransactionKind.debt => _tr('Долг'),
      };

  /// The user's comment: the title when it is not just the category name or
  /// the default title of the operation kind.
  String _transactionComment(MoneyTransaction transaction) {
    final defaultTitle = switch (transaction.kind) {
      TransactionKind.expense => transaction.categoryName,
      TransactionKind.income => 'Доход',
      TransactionKind.transfer => 'Перевод',
      TransactionKind.savings => null,
      TransactionKind.debt => null,
    };
    return transaction.title == defaultTitle ? '' : transaction.title;
  }

  String _transactionDate(MoneyTransaction transaction) =>
      _dateOf(transaction).toIso8601String().split('T').first;

  String _transactionsAsCsv(List<MoneyTransaction> transactions) {
    String escape(String value) => '"${value.replaceAll('"', '""')}"';
    String safeText(String value) {
      // Spreadsheet apps may execute a cell beginning with a formula marker.
      // The apostrophe keeps the exported value as plain text in CSV readers.
      final isFormula = RegExp(r'^[\t\r\n ]*[=+\-@]').hasMatch(value);
      return escape(isFormula ? "'$value" : value);
    }

    final rows = <String>[
      'Дата,Тип,Категория,Сумма,Валюта,Счёт,Счёт-источник,Комментарий',
      ...transactions.map((transaction) => [
            escape(_transactionDate(transaction)),
            escape(_transactionType(transaction)),
            safeText(transaction.categoryName ?? transaction.title),
            escape(transaction.amount.toStringAsFixed(2)),
            escape(_currency),
            safeText(transaction.account ?? ''),
            safeText(transaction.fromAccount ?? ''),
            safeText(_transactionComment(transaction)),
          ].join(',')),
    ];
    return '${rows.join('\n')}\n';
  }

  String _transactionsAsText(List<MoneyTransaction> transactions) => [
        'Операции Coinly',
        '',
        ...transactions.map((transaction) => [
              _transactionDate(transaction),
              _transactionType(transaction),
              if (transaction.categoryName != null) transaction.categoryName!,
              if (_transactionComment(transaction).isNotEmpty)
                _transactionComment(transaction),
              '${_money(transaction.amount)} $_currency',
              if (transaction.account != null) transaction.account!,
            ].join(' · ')),
        '',
      ].join('\n');

  String _transactionsAsMarkdown(List<MoneyTransaction> transactions) {
    String escape(String value) =>
        value.replaceAll('|', '\\|').replaceAll('\n', ' ');
    final rows = transactions.map((transaction) =>
        '| ${_transactionDate(transaction)} | ${_transactionType(transaction)} | ${escape(transaction.categoryName ?? '')} | ${transaction.amount.toStringAsFixed(2)} $_currency | ${escape(transaction.account ?? '')} | ${escape(_transactionComment(transaction))} |');
    return [
      '# Операции Coinly',
      '',
      '| Дата | Тип | Категория | Сумма | Счёт | Комментарий |',
      '| --- | --- | --- | ---: | --- | --- |',
      ...rows,
      '',
    ].join('\n');
  }

  Future<void> _importData() async {
    try {
      final file = await FilePicker.pickFile(
        dialogTitle: _tr('Выберите резервную копию Coinly'),
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
      if (file == null || !mounted) return;
      final bytes = await _readBackupBytes(file);
      final decoded = jsonDecode(utf8.decode(bytes));
      if (decoded is! Map<String, dynamic> ||
          decoded['format'] != CoinlyBackup.format ||
          !const {1, 2, 3, CoinlyBackup.version}.contains(decoded['version'])) {
        throw const FormatException('Invalid Coinly backup');
      }
      final full = decoded['version'] == CoinlyBackup.version;
      if (!mounted) return;
      Map<String, dynamic>? payload = full ? null : decoded;
      var retry = false;
      while (payload == null) {
        if (!mounted) return;
        final choice = await _showBackupPasswordSheet(
          context,
          creating: false,
          retry: retry,
        );
        final password = choice?.password;
        if (password == null || !mounted) return;
        payload = await CoinlyBackup.decrypt(decoded, password);
        retry = true;
      }
      if (!mounted) return;
      final dataJson = payload['data'];
      if (dataJson is! Map<String, dynamic> || !_isValidBackupData(dataJson)) {
        throw const FormatException('Invalid Coinly backup data');
      }
      final imported = AppData.fromJson(dataJson);
      final settings = payload['settings'];
      final rawCards = payload['cards'];
      if (full &&
          (settings is! Map<String, dynamic> ||
              !widget.storage._validBackupSettings(settings) ||
              !_isSafeList(rawCards))) {
        throw const FormatException('Invalid Coinly backup settings');
      }
      final cards = full
          ? _jsonList(rawCards).map(CardDetails.fromJson).toList()
          : _cards;
      final confirmed = await _confirmCoinlyAction(
        context,
        title: 'Импортировать данные?',
        description: full
            ? 'Данные, реквизиты карт, настройки и PIN будут восстановлены из копии. Если в копии включён PIN, потребуется войти с ним.'
            : 'Текущие операции, счета, категории, цели и шаблоны будут заменены. Реквизиты карт и PIN не изменятся.',
        confirmLabel: 'Импортировать',
        icon: Icons.restore_rounded,
      );
      if (confirmed != true || !mounted) return;
      if (full) {
        final applyRestored = widget.onBackupRestored;
        await _enqueueStorageWrite(() => widget.storage
            .restoreBackup(imported, cards, settings as Map<String, dynamic>));
        if (mounted) _showNotice(context, 'Данные импортированы');
        await applyRestored?.call(imported, cards);
        return;
      }
      setState(() {
        _transactions = imported.transactions;
        _accounts = imported.accounts;
        _syncBalance();
        _categories = imported.categories;
        _goals = imported.goals;
        _quickExpenses = List.of(imported.quickExpenses);
        _currency = imported.currency;
        _displayCurrency = imported.currency;
      });
      await _persist();
      if (mounted) _showNotice(context, 'Данные импортированы');
    } on FormatException catch (error) {
      if (mounted) {
        _showNotice(
          context,
          error.message == 'Backup is too large'
              ? 'Файл слишком большой'
              : 'Это не резервная копия Coinly',
        );
      }
    } catch (_) {
      if (mounted) _showNotice(context, 'Не удалось восстановить копию');
    }
  }

  bool _isValidBackupData(Map<String, dynamic> json) =>
      _isSafeNumber(json['balance']) &&
      _isSafeList(json['transactions']) &&
      _jsonList(json['transactions']).every((item) =>
          item['kind'] != 'debt' || DebtChange.tryFromJson(item) != null) &&
      _isSafeList(json['accounts']) &&
      _hasValidAccountNames(json['accounts']) &&
      _isSafeList(json['categories']) &&
      _isSafeList(json['goals']) &&
      (json['quickExpenses'] == null || _isSafeList(json['quickExpenses']));

  bool _hasValidAccountNames(Object? value) {
    if (value is! List) return false;
    final names = <String>{};
    for (final entry in value) {
      if (entry is! Map) return false;
      final name = entry['name'];
      if (name is! String) return false;
      final normalized = name.trim();
      if (normalized.isEmpty ||
          normalized.length > 60 ||
          !names.add(normalized.toLowerCase())) {
        return false;
      }
    }
    return true;
  }

  bool _isSafeNumber(Object? value) => value is num && value.isFinite;

  bool _isSafeList(Object? value) =>
      value is List &&
      value.every((entry) {
        if (entry is! Map) return false;
        return entry.values.every((value) =>
            value == null ||
            value is bool ||
            value is String ||
            _isSafeNumber(value));
      });

  Future<Uint8List> _readBackupBytes(PlatformFile file) async {
    final chunks = <Uint8List>[];
    var length = 0;
    await for (final chunk in file.readAsByteStream()) {
      length += chunk.length;
      if (length > CoinlyBackup.maxBytes) {
        throw const FormatException('Backup is too large');
      }
      chunks.add(chunk);
    }
    final result = Uint8List(length);
    var offset = 0;
    for (final chunk in chunks) {
      result.setRange(offset, offset + chunk.length, chunk);
      offset += chunk.length;
    }
    return result;
  }

  Future<void> _changeCurrency(String currency) async {
    setState(() {
      _currency = currency;
      _displayCurrency = currency;
    });
    await _persist();
  }

  Future<void> _clearData() async {
    final firstConfirmation = await _confirmCoinlyAction(
      context,
      title: 'Очистить данные приложения?',
      description:
          'Будут удалены операции, счета, цели, шаблоны и реквизиты карт. Рекомендуем сначала сделать экспорт данных.',
      confirmLabel: 'Продолжить',
      icon: Icons.delete_outline_rounded,
      destructive: true,
    );
    if (firstConfirmation != true || !mounted) return;
    final secondConfirmation = await _confirmCoinlyAction(
      context,
      title: 'Подтвердите очищение',
      description: 'Восстановить удалённые данные будет нельзя.',
      confirmLabel: 'Очистить всё',
      icon: Icons.delete_outline_rounded,
      destructive: true,
    );
    if (secondConfirmation != true || !mounted) return;
    final empty = AppData.empty(currency: _currency);
    setState(() {
      _transactions = empty.transactions;
      _accounts = empty.accounts;
      _syncBalance();
      _categories = empty.categories;
      _goals = empty.goals;
      _quickExpenses = [];
      _cards = [];
    });
    await _enqueueStorageWrite(() => widget.storage.clearFinancialData(empty));
    _syncWidgets();
    if (mounted) _showNotice(context, 'Данные приложения очищены');
  }
}

class PageFrame extends StatelessWidget {
  const PageFrame({
    super.key,
    required this.child,
    this.controller,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 12),
  });
  final Widget child;
  final ScrollController? controller;
  final EdgeInsets padding;
  @override
  Widget build(BuildContext context) => ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
        child: SingleChildScrollView(
          controller: controller,
          padding: padding.add(EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          )),
          child: child,
        ),
      );
}

class AppPageRoute<T> extends PageRouteBuilder<T> {
  AppPageRoute({required WidgetBuilder builder})
      : super(
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionDuration: const Duration(milliseconds: 240),
          reverseTransitionDuration: const Duration(milliseconds: 190),
          transitionsBuilder: (context, animation, secondaryAnimation, child) =>
              MediaQuery.disableAnimationsOf(context)
                  ? child
                  : SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(.035, 0),
                        end: Offset.zero,
                      )
                          .chain(CurveTween(curve: _motionCurve))
                          .animate(animation),
                      child: child,
                    ),
        );
}

class SelectorOption<T> {
  const SelectorOption(this.value, this.label);
  final T value;
  final String label;
}

class PillSelector<T> extends StatelessWidget {
  const PillSelector(
      {super.key,
      required this.value,
      required this.options,
      required this.onChanged});
  final T value;
  final List<SelectorOption<T>> options;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      color: colors.surfaceContainerLow,
      shape: _panelShape(context, radius: 16),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Row(
          children: options.map((option) {
            final selected = option.value == value;
            return Expanded(
              child: Semantics(
                selected: selected,
                child: InkWell(
                  onTap: () => onChanged(option.value),
                  borderRadius: BorderRadius.circular(13),
                  child: AnimatedContainer(
                    duration: _motionDuration(context, _quickMotion),
                    curve: _motionCurve,
                    constraints: const BoxConstraints(minHeight: 44),
                    alignment: Alignment.center,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 3, vertical: 6),
                    decoration: BoxDecoration(
                      color: selected ? colors.primaryContainer : null,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: Text(
                      option.label,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight:
                            selected ? FontWeight.w800 : FontWeight.w600,
                        color: selected
                            ? colors.onPrimaryContainer
                            : colors.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}

class SoftChoiceChip extends StatelessWidget {
  const SoftChoiceChip(
      {super.key,
      required this.label,
      required this.icon,
      required this.color,
      required this.selected,
      required this.onTap});
  final String label;
  final IconData icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = _accentFor(context, color);
    return Padding(
      padding: const EdgeInsets.all(1),
      child: Semantics(
        selected: selected,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: _motionDuration(context, _quickMotion),
            curve: _motionCurve,
            constraints: const BoxConstraints(minHeight: 64),
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 8),
            decoration: BoxDecoration(
              color: selected
                  ? accent.withValues(alpha: .09)
                  : colors.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: selected
                    ? accent.withValues(alpha: .72)
                    : colors.outlineVariant,
              ),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _interfaceIcon(icon, accent, size: 20, selected: selected),
                const SizedBox(height: 5),
                Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    height: 1.15,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color:
                        selected ? colors.onSurface : colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class ChoiceGrid extends StatelessWidget {
  const ChoiceGrid({super.key, required this.items});
  final List<Widget> items;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) {
          const gap = 8.0;
          final width = (constraints.maxWidth - gap * 2) / 3;
          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: items
                .map((item) => SizedBox(width: width, child: item))
                .toList(),
          );
        },
      );
}

class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.item, this.onTap});
  final MoneyTransaction item;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final transfer = item.kind == TransactionKind.transfer;
    final sign = item.amount > 0 ? '+' : (item.amount < 0 ? '−' : '');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 12),
        child: Row(
          children: [
            _OptionIcon(icon: item.icon, color: item.color, size: 40),
            const SizedBox(width: 12),
            Expanded(
              flex: 3,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  material.Text(
                      item.kind == TransactionKind.expense
                          ? item.title == item.categoryName
                              ? _categoryLabel(item.title, item.icon)
                              : item.title
                          : _tr(item.title),
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text(
                    transfer
                        ? _transferRoute(item)
                        : _transactionSubtitle(item),
                    maxLines: transfer ? 1 : 2,
                    overflow: TextOverflow.ellipsis,
                    style:
                        TextStyle(color: colors.onSurfaceVariant, fontSize: 12),
                  ),
                  if (transfer)
                    Text(
                      _operationDateLabel(_dateOf(item)),
                      style: TextStyle(
                          color: colors.onSurfaceVariant, fontSize: 11),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 2,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerEnd,
                child: MoneyText(
                  transfer
                      ? _money(item.amount)
                      : '$sign${_money(item.amount.abs())}',
                  textAlign: TextAlign.right,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    color: transfer
                        ? colors.primary
                        : item.amount > 0
                            ? colors.secondary
                            : colors.onSurface,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(
      {required this.child,
      this.onTap,
      this.padding = const EdgeInsets.all(16)});
  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surface,
        shape: _panelShape(context),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      );
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title, this.action = '', this.onTap});
  final String title, action;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: Theme.of(context).textTheme.titleLarge),
            ),
          ),
          if (action.isNotEmpty && onTap != null)
            TextButton.icon(
              onPressed: onTap,
              iconAlignment: IconAlignment.end,
              icon: const _CoinlyIcon(Icons.arrow_forward_rounded, size: 16),
              label: Text(action),
            ),
        ],
      );
}

class _NavBar extends StatelessWidget {
  const _NavBar({
    required this.index,
    required this.onChanged,
    this.highlightedIndex,
  });
  final int index;
  final ValueChanged<int> onChanged;
  final int? highlightedIndex;
  @override
  Widget build(BuildContext context) {
    const items = [
      (LucideIcons.house, LucideIcons500.house, 'Главная'),
      (LucideIcons.receiptText, LucideIcons500.receiptText, 'Операции'),
      (LucideIcons.wallet, LucideIcons500.wallet, 'Счета'),
      (LucideIcons.layoutGrid, LucideIcons500.layoutGrid, 'Категории'),
      (
        LucideIcons.chartNoAxesColumnIncreasing,
        LucideIcons500.chartNoAxesColumnIncreasing,
        'Аналитика'
      ),
    ];
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final background = theme.scaffoldBackgroundColor;
    final duration = _motionDuration(context, _quickMotion);
    final textStyle = theme.textTheme.labelMedium!.copyWith(fontSize: 11);
    final labelHeight =
        MediaQuery.textScalerOf(context).scale(15).clamp(15.0, 22.0);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [background.withValues(alpha: 0), background],
          stops: const [0, .76],
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(26),
              boxShadow: [
                BoxShadow(
                  color: _navy.withValues(alpha: .14),
                  blurRadius: 24,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(26),
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
                child: Material(
                  color: colors.surfaceContainer.withValues(alpha: .96),
                  shape: _panelShape(context, radius: 26),
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                    children: [
                      for (final (i, item) in items.indexed)
                        Expanded(
                          child: Semantics(
                            button: true,
                            selected: index == i,
                            label: _tr(item.$3),
                            excludeSemantics: true,
                            onTap: () => onChanged(i),
                            child: InkWell(
                              onTap: () => onChanged(i),
                              borderRadius: BorderRadius.circular(18),
                              child: AnimatedContainer(
                                duration: duration,
                                curve: _motionCurve,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 3,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                    color: highlightedIndex == i
                                        ? colors.primary
                                        : Colors.transparent,
                                  ),
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      index == i ? item.$2 : item.$1,
                                      color: index == i
                                          ? colors.primary
                                          : colors.onSurfaceVariant,
                                      size: 23,
                                    ),
                                    const SizedBox(height: 2),
                                    SizedBox(
                                      height: labelHeight,
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          item.$3,
                                          maxLines: 1,
                                          style: textStyle.copyWith(
                                            fontWeight: index == i
                                                ? FontWeight.w800
                                                : FontWeight.w600,
                                            color: index == i
                                                ? colors.primary
                                                : colors.onSurfaceVariant,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    AnimatedContainer(
                                      duration: duration,
                                      curve: _motionCurve,
                                      width: index == i ? 16 : 0,
                                      height: 3,
                                      decoration: ShapeDecoration(
                                        color: colors.primary,
                                        shape: const StadiumBorder(),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String _money(double value) {
  final decimal = _appLanguage == AppLanguage.english ? '.' : ',';
  final separator = _appLanguage == AppLanguage.english ? ',' : ' ';
  final sign = value < 0 ? '-' : '';
  final text = value.abs().toStringAsFixed(2);
  final parts = text.split('.');
  if (parts.length != 2 || text.contains('e')) return '$sign$text';
  final chars = parts.first.split('').reversed.toList();
  final grouped = <String>[];
  for (var i = 0; i < chars.length; i++) {
    if (i > 0 && i % 3 == 0) {
      grouped.add(separator);
    }
    grouped.add(chars[i]);
  }
  return '$sign${grouped.reversed.join()}$decimal${parts[1]}';
}

String _lastFour(String number) {
  final compact = number.replaceAll(RegExp(r'\s+'), '');
  return compact.length <= 4 ? compact : compact.substring(compact.length - 4);
}

DateTime _dateOf(MoneyTransaction item) {
  if (item.date != null) {
    return item.date!.toLocal();
  }
  final today = DateTime.now();
  if (item.subtitle.contains('Вчера')) {
    return DateTime(today.year, today.month, today.day - 1);
  }
  if (item.subtitle.contains('18 августа')) {
    return DateTime(today.year, 8, 18);
  }
  return DateTime(today.year, today.month, today.day);
}

bool _sameMonth(DateTime first, DateTime second) =>
    first.year == second.year && first.month == second.month;

String _monthName(DateTime date) {
  const russianNames = [
    'январь',
    'февраль',
    'март',
    'апрель',
    'май',
    'июнь',
    'июль',
    'август',
    'сентябрь',
    'октябрь',
    'ноябрь',
    'декабрь'
  ];
  const englishNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  final names =
      _appLanguage == AppLanguage.english ? englishNames : russianNames;
  return names[date.month - 1];
}

String _monthTitle(DateTime date) => '${_monthName(date)} ${date.year}';

String _operationDateLabel(DateTime date) {
  final today = DateTime.now();
  if (date.year == today.year &&
      date.month == today.month &&
      date.day == today.day) {
    return _appLanguage == AppLanguage.english ? 'Today' : 'Сегодня';
  }
  final yesterday = today.subtract(const Duration(days: 1));
  if (date.year == yesterday.year &&
      date.month == yesterday.month &&
      date.day == yesterday.day) {
    return _appLanguage == AppLanguage.english ? 'Yesterday' : 'Вчера';
  }
  final dayBeforeYesterday = today.subtract(const Duration(days: 2));
  if (date.year == dayBeforeYesterday.year &&
      date.month == dayBeforeYesterday.month &&
      date.day == dayBeforeYesterday.day) {
    return _appLanguage == AppLanguage.english
        ? 'Day before yesterday'
        : 'Позавчера';
  }
  const russianNames = [
    'янв.',
    'фев.',
    'мар.',
    'апр.',
    'мая',
    'июн.',
    'июл.',
    'авг.',
    'сен.',
    'окт.',
    'ноя.',
    'дек.'
  ];
  const englishNames = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  final names =
      _appLanguage == AppLanguage.english ? englishNames : russianNames;
  final isCurrentYear = date.year == today.year;
  if (_appLanguage == AppLanguage.english) {
    return '${names[date.month - 1]} ${date.day}'
        '${isCurrentYear ? '' : ', ${date.year}'}';
  }
  return '${date.day} ${names[date.month - 1]}'
      '${isCurrentYear ? '' : ' ${date.year}'}';
}

String _transactionSubtitle(MoneyTransaction item) {
  final date = _operationDateLabel(_dateOf(item));
  final account = item.account;
  if (account != null && account.isNotEmpty) return '$account · $date';

  // Old backups may not contain an account name. Preserve their text while
  // replacing the previously saved relative date with the actual operation date.
  final legacyPrefix = item.subtitle.split(' · ').first.trim();
  return legacyPrefix.isEmpty ? date : '$legacyPrefix · $date';
}

String _transferRoute(MoneyTransaction item) {
  final source = item.fromAccount;
  final destination = item.account;
  if (source != null && destination != null) return '$source → $destination';
  return item.subtitle.split(' · ').first.trim();
}

void _showNotice(
  BuildContext context,
  String text, {
  String? actionLabel,
  VoidCallback? onAction,
}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(text),
      action: actionLabel == null || onAction == null
          ? null
          : SnackBarAction(label: actionLabel, onPressed: onAction),
      behavior: SnackBarBehavior.floating,
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
    ));
}
