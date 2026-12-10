part of '../main.dart';

class _LoanSimulator extends StatefulWidget {
  const _LoanSimulator();

  @override
  State<_LoanSimulator> createState() => _LoanSimulatorState();
}

class _LoanSimulatorState extends State<_LoanSimulator> {
  final _form = GlobalKey<FormState>();
  final _comparison = GlobalKey();
  final _principal = TextEditingController();
  final _rate = TextEditingController();
  final _months = TextEditingController();
  final _first = TextEditingController();
  final _second = TextEditingController();
  bool _recurring = true;
  List<LoanRepayment>? _results;

  @override
  void dispose() {
    for (final controller in [_principal, _rate, _months, _first, _second]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _clearResults() {
    if (_results != null) setState(() => _results = null);
  }

  String? _validateAmount(String? input, {required bool optional}) {
    if (optional && (input == null || input.trim().isEmpty)) return null;
    final amount = _parseAmount(input ?? '');
    if (!optional && (amount == null || amount < .01)) {
      return _tr('Введите сумму больше нуля');
    }
    if (amount == null ||
        !amount.isFinite ||
        amount < 0 ||
        amount > 999999999999.99) {
      return _tr('Введите корректную сумму');
    }
    return null;
  }

  void _calculate() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    final principal = (_parseAmount(_principal.text)! * 100).round();
    final rate = _parseAmount(_rate.text)!;
    final months = int.parse(_months.text);
    final extras = [
      0,
      ((_parseAmount(_first.text) ?? 0) * 100).round(),
      ((_parseAmount(_second.text) ?? 0) * 100).round(),
    ];
    setState(() {
      _results = [
        for (final extra in extras)
          calculateLoanRepayment(
            principalCents: principal,
            annualRate: rate,
            months: months,
            extraCents: extra,
            recurring: _recurring,
          ),
      ];
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_comparison.currentContext case final target?) {
        Scrollable.ensureVisible(target,
            duration: MediaQuery.disableAnimationsOf(target)
                ? Duration.zero
                : const Duration(milliseconds: 220));
      }
    });
  }

  Widget _moneyField(
    TextEditingController controller,
    String label, {
    bool optional = false,
  }) =>
      TextFormField(
        controller: controller,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [_moneyInputFormatter],
        textInputAction: optional && controller == _second
            ? TextInputAction.done
            : TextInputAction.next,
        decoration: InputDecoration(
          prefixIcon: const _CurrencyInputPrefix(),
          labelText: _tr(label),
          hintText: optional ? '0,00' : null,
        ),
        validator: (value) => _validateAmount(value, optional: optional),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final results = _results;
    final helpStyle = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Симулятор кредита'),
        backgroundColor: theme.scaffoldBackgroundColor,
        scrolledUnderElevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          child: Form(
            key: _form,
            onChanged: _clearResults,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionTitle(title: 'Условия кредита'),
                      const SizedBox(height: 12),
                      _moneyField(_principal, 'Остаток кредита'),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _rate,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [_moneyInputFormatter],
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: _tr('Годовая ставка, %'),
                        ),
                        validator: (text) {
                          final rate = _parseAmount(text ?? '');
                          return rate == null ||
                                  !rate.isFinite ||
                                  rate < 0 ||
                                  rate > 1000
                              ? _tr('Введите ставку от 0 до 1000%')
                              : null;
                        },
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _months,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        textInputAction: TextInputAction.next,
                        decoration: InputDecoration(
                          labelText: _tr('Осталось месяцев'),
                        ),
                        validator: (text) {
                          final months = int.tryParse(text ?? '');
                          return months == null || months < 1 || months > 600
                              ? _tr('Введите срок от 1 до 600 месяцев')
                              : null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                _Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _SectionTitle(title: 'Досрочные взносы'),
                      const SizedBox(height: 12),
                      PillSelector<bool>(
                        value: _recurring,
                        onChanged: (value) => setState(() {
                          _recurring = value;
                          _results = null;
                        }),
                        options: const [
                          SelectorOption(true, 'Ежемесячно'),
                          SelectorOption(false, 'Один раз'),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        _recurring
                            ? 'К каждому платежу. Ежемесячный платёж сохраняется, срок сокращается.'
                            : 'К ближайшему платежу. Ежемесячный платёж сохраняется, срок сокращается.',
                        style: helpStyle,
                      ),
                      const SizedBox(height: 12),
                      _moneyField(_first, 'Взнос для варианта А',
                          optional: true),
                      const SizedBox(height: 12),
                      _moneyField(_second, 'Взнос для варианта Б',
                          optional: true),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _SheetPrimaryButton(label: 'Рассчитать', onPressed: _calculate),
                const SizedBox(height: 8),
                Text(
                  'Аннуитетный график с фиксированной ставкой. Расчёт без комиссий и страховки.',
                  style: helpStyle,
                ),
                if (results != null) ...[
                  const SizedBox(height: 20),
                  KeyedSubtree(
                    key: _comparison,
                    child: const _SectionTitle(title: 'Сравнение'),
                  ),
                  const SizedBox(height: 8),
                  _SummaryCard(
                    accent: theme.colorScheme.primary,
                    child: _resultRow(
                      'Аннуитетный платёж',
                      MoneyText(_money(results.first.paymentCents / 100)),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _resultCard('Без досрочных взносов', results[0]),
                  _resultCard('Вариант А', results[1], baseline: results[0]),
                  _resultCard('Вариант Б', results[2], baseline: results[0]),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _resultCard(String title, LoanRepayment result,
      {LoanRepayment? baseline}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _Card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            _resultRow('Срок, мес.', Text(result.months.toString())),
            _resultRow(
                'Переплата', MoneyText(_money(result.interestCents / 100))),
            if (baseline != null) ...[
              const Divider(),
              _resultRow(
                'Месяцев сэкономлено',
                Text((baseline.months - result.months).toString()),
              ),
              _resultRow(
                'Экономия на процентах',
                MoneyText(
                  _money((baseline.interestCents - result.interestCents) / 100),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _resultRow(String label, Widget value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            const SizedBox(width: 8),
            Flexible(
              child: Align(
                alignment: AlignmentDirectional.centerEnd,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: DefaultTextStyle.merge(
                    style: const TextStyle(fontWeight: FontWeight.w800),
                    child: value,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
}
