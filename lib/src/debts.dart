part of '../main.dart';

String _debtDateLabel(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';

enum DebtDirection {
  receivable('Мне должны', Icons.north_east_rounded, _mint),
  payable('Я должен', Icons.south_west_rounded, _coral);

  const DebtDirection(this.label, this.icon, this.color);

  final String label;
  final IconData icon;
  final Color color;
}

class DebtChange {
  const DebtChange(this.direction, this.person, this.cents, this.note);

  final DebtDirection direction;
  final String person;
  final int cents;
  final String note;

  String get key => person.trim().toLowerCase();

  MoneyTransaction transaction(DateTime date, {String? account}) {
    final delta = direction == DebtDirection.receivable ? -cents : cents;
    return MoneyTransaction(
      note.isEmpty ? person : '$person · $note',
      [if (account != null) account, _operationDateLabel(date)].join(' · '),
      account == null ? 0 : delta / 100,
      direction.icon,
      direction.color,
      kind: TransactionKind.debt,
      account: account,
      date: date,
      debt: this,
    );
  }

  Map<String, Object> toJson() => {
        'debtDirection': direction.name,
        'debtPerson': person,
        'debtCents': cents.toString(),
        if (note.isNotEmpty) 'debtNote': note,
      };

  static DebtChange? tryFromJson(Map<String, dynamic> json) {
    final direction = DebtDirection.values
        .where((item) => item.name == json['debtDirection'])
        .firstOrNull;
    final person = _nonEmptyString(json['debtPerson'])?.trim();
    final storedCents = json['debtCents'];
    final cents = storedCents is String ? int.tryParse(storedCents) : null;
    if (direction == null ||
        person == null ||
        cents == null ||
        cents == 0 ||
        cents.abs() >= 100000000000000) {
      return null;
    }
    final delta = direction == DebtDirection.receivable ? -cents : cents;
    if (json['amount'] != (json['account'] == null ? 0 : delta / 100)) {
      return null;
    }
    return DebtChange(
        direction, person, cents, _nonEmptyString(json['debtNote']) ?? '');
  }
}

class _DebtGroup {
  _DebtGroup(this.person);

  final String person;
  final entries = <MoneyTransaction>[];
  int cents = 0;
}

Map<String, _DebtGroup> _debtGroups(
    List<MoneyTransaction> transactions, DebtDirection direction) {
  final groups = <String, _DebtGroup>{};
  for (final entry in transactions) {
    final debt = entry.debt;
    if (debt == null || debt.direction != direction) continue;
    final group = groups.putIfAbsent(debt.key, () => _DebtGroup(debt.person));
    group.entries.add(entry);
    group.cents += debt.cents;
  }
  return groups;
}

class _DebtDashboardCards extends StatelessWidget {
  const _DebtDashboardCards({required this.transactions, required this.onOpen});

  final List<MoneyTransaction> transactions;
  final ValueChanged<DebtDirection> onOpen;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const _SectionTitle(title: 'Долги', action: ''),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final direction in DebtDirection.values) ...[
                if (direction == DebtDirection.payable)
                  const SizedBox(width: 10),
                Expanded(child: _summary(context, direction)),
              ],
            ],
          ),
        ],
      );

  Widget _summary(BuildContext context, DebtDirection direction) {
    final active = _debtGroups(transactions, direction)
        .values
        .where((group) => group.cents > 0);
    final total = active.fold<int>(0, (sum, group) => sum + group.cents);
    return Material(
      color: Theme.of(context).brightness == Brightness.dark
          ? _surfaceHigh
          : const Color(0xFFF2F4F7),
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => onOpen(direction),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                _OptionIcon(icon: direction.icon, color: direction.color),
                const Spacer(),
                const Icon(Icons.chevron_right_rounded,
                    size: 19, color: _muted),
              ]),
              const SizedBox(height: 10),
              Text(direction.label,
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 3),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: MoneyText(_money(total / 100),
                    style: const TextStyle(
                        fontSize: 19, fontWeight: FontWeight.w800)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DebtsPage extends StatefulWidget {
  const _DebtsPage(
      {required this.direction,
      required this.transactions,
      required this.onAdd,
      required this.onRemove});

  final DebtDirection direction;
  final List<MoneyTransaction> transactions;
  final Future<void> Function(BuildContext, DebtDirection,
      {String? person, required bool returning}) onAdd;
  final Future<void> Function(BuildContext, MoneyTransaction) onRemove;

  @override
  State<_DebtsPage> createState() => _DebtsPageState();
}

class _DebtsPageState extends State<_DebtsPage> {
  bool _ascending = false;

  Color get _accent {
    final direction = widget.direction;
    if (Theme.of(context).brightness == Brightness.dark) return direction.color;
    return direction == DebtDirection.receivable
        ? const Color(0xFF176B58)
        : const Color(0xFF9A3D33);
  }

  Future<void> _add({String? person, bool returning = false}) async {
    await widget.onAdd(context, widget.direction,
        person: person, returning: returning);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final direction = widget.direction;
    final theme = Theme.of(context);
    final groups = _debtGroups(widget.transactions, direction).values.toList()
      ..sort((left, right) {
        final settled =
            (left.cents <= 0 ? 1 : 0).compareTo(right.cents <= 0 ? 1 : 0);
        if (settled != 0) return settled;
        return _ascending
            ? left.cents.compareTo(right.cents)
            : right.cents.compareTo(left.cents);
      });
    final total =
        groups.fold<int>(0, (sum, group) => sum + math.max(0, group.cents));
    return Scaffold(
      appBar: AppBar(
        title: Text(direction.label),
        backgroundColor: theme.scaffoldBackgroundColor,
        scrolledUnderElevation: 0,
        actions: [
          if (groups.length > 1)
            IconButton(
              onPressed: () => setState(() => _ascending = !_ascending),
              tooltip: _tr(
                  _ascending ? 'По убыванию суммы' : 'По возрастанию суммы'),
              icon: Icon(_ascending
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
          children: [
            _overview(total),
            const SizedBox(height: 16),
            if (groups.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 28),
                child: Column(
                  children: [
                    _OptionIcon(
                        icon: Icons.receipt_long_rounded, color: _accent),
                    const SizedBox(height: 10),
                    Text('Пока нет записей',
                        style: TextStyle(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ],
                ),
              ),
            for (final group in groups) _personCard(group),
          ],
        ),
      ),
    );
  }

  Widget _overview(int total) {
    final theme = Theme.of(context);
    final surface = theme.colorScheme.surface;
    final accent = _accent;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.alphaBlend(accent.withValues(alpha: .16), surface),
            surface
          ],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: accent.withValues(alpha: .25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Остаток по долгам',
                        style: theme.textTheme.labelLarge
                            ?.copyWith(color: accent)),
                    const SizedBox(height: 5),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: MoneyText(_money(total / 100),
                          style: theme.textTheme.headlineLarge?.copyWith(
                            height: 1.1,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -1.25,
                          )),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              _OptionIcon(icon: widget.direction.icon, color: accent),
            ],
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _add,
            icon: const Icon(Icons.add_rounded, size: 20),
            label: const Text('Добавить долг'),
            style: FilledButton.styleFrom(
              backgroundColor: accent,
              foregroundColor:
                  theme.brightness == Brightness.dark ? _navy : Colors.white,
              minimumSize: const Size.fromHeight(44),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _personCard(_DebtGroup group) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = _accent;
    final entries = group.entries
      ..sort((a, b) => _dateOf(b).compareTo(_dateOf(a)));
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: colors.outlineVariant.withValues(alpha: .5)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
          shape: const RoundedRectangleBorder(),
          collapsedShape: const RoundedRectangleBorder(),
          key: PageStorageKey(group.person.toLowerCase()),
          iconColor: accent,
          collapsedIconColor: colors.onSurfaceVariant,
          leading:
              _OptionIcon(icon: Icons.person_outline_rounded, color: accent),
          title: material.Text(group.person,
              style: theme.textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.w800)),
          subtitle: group.cents > 0
              ? FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: MoneyText(_money(group.cents / 100),
                      style:
                          theme.textTheme.titleMedium?.copyWith(color: accent)),
                )
              : const Text('Долг закрыт'),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      if (group.cents > 0)
                        FilledButton.tonalIcon(
                          onPressed: () =>
                              _add(person: group.person, returning: true),
                          icon: const Icon(Icons.keyboard_return_rounded,
                              size: 16),
                          label: const Text('Записать возврат'),
                          style: FilledButton.styleFrom(
                            backgroundColor: Color.alphaBlend(
                                accent.withValues(alpha: .15), colors.surface),
                            foregroundColor: accent,
                            minimumSize: const Size(44, 44),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      TextButton.icon(
                        onPressed: () => _add(person: group.person),
                        icon: const Icon(Icons.add_rounded, size: 17),
                        label: const Text('Добавить долг'),
                        style: TextButton.styleFrom(
                          foregroundColor: colors.onSurface,
                          minimumSize: const Size(44, 44),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 8),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('История операций',
                      style: theme.textTheme.labelMedium
                          ?.copyWith(color: colors.onSurfaceVariant)),
                  const SizedBox(height: 5),
                  for (final entry in entries) ...[
                    Divider(
                        height: 1,
                        color: colors.outlineVariant.withValues(alpha: .5)),
                    _entryTile(entry),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _entryTile(MoneyTransaction entry) {
    final debt = entry.debt!;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final repaid = debt.cents < 0;
    final entryColor = repaid
        ? (theme.brightness == Brightness.dark
            ? _mint
            : const Color(0xFF176B58))
        : colors.onSurface;
    final date = _debtDateLabel(_dateOf(entry));
    final caption =
        [date, if (entry.account != null) entry.account!].join(' · ');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          _OptionIcon(
            icon: repaid ? Icons.keyboard_return_rounded : Icons.add_rounded,
            color: repaid ? entryColor : _accent,
          ),
          const SizedBox(width: 9),
          Expanded(
            flex: 3,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (debt.note.isEmpty)
                  Text(repaid ? 'Возврат' : 'Долг',
                      style: theme.textTheme.titleSmall)
                else
                  material.Text(debt.note, style: theme.textTheme.titleSmall),
                const SizedBox(height: 2),
                material.Text(caption,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            flex: 2,
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: MoneyText(
                    '${repaid ? '−' : '+'} ${_money(debt.cents.abs() / 100)}',
                    style: TextStyle(
                        color: entryColor,
                        fontSize: 14,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          ),
          IconButton(
            tooltip: _tr('Удалить запись о долге?'),
            icon: Icon(Icons.delete_outline_rounded,
                size: 18, color: colors.onSurfaceVariant),
            onPressed: () async {
              await widget.onRemove(context, entry);
              if (mounted) setState(() {});
            },
          ),
        ],
      ),
    );
  }
}

class _DebtForm extends StatefulWidget {
  const _DebtForm(
      {required this.direction,
      this.person,
      this.remaining,
      required this.accounts});

  final DebtDirection direction;
  final String? person;
  final int? remaining;
  final List<BudgetAccount> accounts;

  @override
  State<_DebtForm> createState() => _DebtFormState();
}

class _DebtFormState extends State<_DebtForm> {
  final _person = TextEditingController();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  var _date = DateTime.now();
  var _movesMoney = false;
  BudgetAccount? _account;
  String? _error;

  bool get _returning => widget.remaining != null;

  @override
  void dispose() {
    _person.dispose();
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final person = widget.person ?? _person.text.trim();
    final amount = double.tryParse(_amount.text.replaceAll(',', '.'));
    if (person.isEmpty) {
      setState(() => _error = 'Введите имя человека');
      return;
    }
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Введите сумму операции');
      return;
    }
    final cents = (amount * 100).round();
    if (_returning && cents > widget.remaining!) {
      setState(() => _error = 'Возврат превышает остаток долга');
      return;
    }
    final needsAccount = _returning || _movesMoney;
    if (needsAccount && _account == null) {
      setState(() => _error = 'Выберите счёт');
      return;
    }
    final debt = DebtChange(widget.direction, person,
        _returning ? -cents : cents, _note.text.trim());
    Navigator.pop(context,
        debt.transaction(_date, account: needsAccount ? _account!.name : null));
  }

  @override
  Widget build(BuildContext context) {
    final action = _returning ? 'Записать возврат' : 'Добавить долг';
    final incoming =
        (widget.direction == DebtDirection.receivable) == _returning;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(action, style: Theme.of(context).textTheme.titleLarge),
        if (widget.person != null) ...[
          const SizedBox(height: 4),
          material.Text(widget.person!),
        ],
        if (_returning)
          MoneyText(_money(widget.remaining! / 100),
              style: const TextStyle(color: _muted)),
        const SizedBox(height: 16),
        if (widget.person == null) ...[
          TextField(
            controller: _person,
            maxLength: 50,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(
                labelText: _tr('Имя человека'), counterText: ''),
          ),
          const SizedBox(height: 10),
        ],
        TextField(
          controller: _amount,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [_moneyInputFormatter],
          decoration: InputDecoration(
              labelText: _tr('Сумма'),
              suffixIcon: const _CurrencyInputSuffix()),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: _note,
          maxLength: 100,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
              labelText: _tr('Комментарий (необязательно)'), counterText: ''),
        ),
        const SizedBox(height: 10),
        _SheetOption(
          label: material.Text(_debtDateLabel(_date)),
          icon: Icons.calendar_today_outlined,
          color: _amber,
          onTap: () async {
            FocusScope.of(context).unfocus();
            final picked = await showDatePicker(
                context: context,
                initialDate: _date,
                firstDate: DateTime(2000),
                lastDate: DateTime.now());
            if (mounted && picked != null) setState(() => _date = picked);
          },
        ),
        if (!_returning)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Деньги уже передали'),
            value: _movesMoney,
            onChanged: (value) => setState(() => _movesMoney = value),
          ),
        if (_returning || _movesMoney) ...[
          const SizedBox(height: 10),
          _SheetOption(
            label: _account == null
                ? const Text('Выберите счёт')
                : material.Text(_account!.name),
            detail:
                Text(incoming ? 'На какой счёт поступили' : 'Списать со счёта'),
            icon: _account?.icon ?? Icons.account_balance_wallet_outlined,
            color: _account?.color ?? _amber,
            onTap: () async {
              if (widget.accounts.isEmpty) {
                setState(() => _error = 'Сначала создайте счёт');
                return;
              }
              final selected =
                  await _pickCoinlyAccount(context, widget.accounts, _account);
              if (mounted && selected != null) {
                setState(() => _account = selected);
              }
            },
          ),
        ],
        const SizedBox(height: 18),
        if (_error case final message?)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(message,
                style: TextStyle(color: Theme.of(context).colorScheme.error)),
          ),
        _SheetPrimaryButton(label: 'Сохранить', onPressed: _save),
      ],
    );
  }
}
