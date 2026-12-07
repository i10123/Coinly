part of '../main.dart';

/// Money set aside for a savings goal from one of the accounts.
class GoalDeposit {
  const GoalDeposit(this.amount, this.account);

  final double amount;
  final BudgetAccount account;
}

/// Creates the operation that moves [deposit] into [goal].
MoneyTransaction goalDepositTransaction(
  SavingsGoal goal,
  GoalDeposit deposit,
  DateTime date,
) =>
    MoneyTransaction(
      _goalDepositTitle(goal.name),
      '${deposit.account.name} · ${_operationDateLabel(date)}',
      -deposit.amount,
      Icons.savings_rounded,
      goal.color,
      kind: TransactionKind.savings,
      account: deposit.account.name,
      date: date,
      goal: goal.name,
    );

class GoalDepositSheet extends StatefulWidget {
  const GoalDepositSheet({
    super.key,
    required this.goal,
    required this.accounts,
    this.dark = true,
  });

  final SavingsGoal goal;
  final List<BudgetAccount> accounts;
  final bool dark;

  @override
  State<GoalDepositSheet> createState() => _GoalDepositSheetState();
}

class _GoalDepositSheetState extends State<GoalDepositSheet> {
  final _amount = TextEditingController();
  late BudgetAccount _account;
  String? _error;

  @override
  void initState() {
    super.initState();
    // Prefer an account that already has money on it.
    _account = widget.accounts.firstWhere(
      (account) => account.balance > 0,
      orElse: () => widget.accounts.first,
    );
    final remaining = widget.goal.target - widget.goal.saved;
    if (remaining > 0 && remaining <= _account.balance) {
      _amount.text = remaining.toStringAsFixed(2).replaceAll('.', ',');
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _save() {
    final value = _parseAmount(_amount.text);
    if (value == null || value <= 0) {
      setState(() => _error = 'Введите сумму больше нуля');
      return;
    }
    Navigator.pop(context, GoalDeposit(value, _account));
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.goal;
    final remaining = math.max(0.0, goal.target - goal.saved);
    final surface = widget.dark ? const Color(0xFF202632) : Colors.white;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * .88,
          ),
          decoration: BoxDecoration(
            color: surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          ),
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: _muted.withValues(alpha: .5),
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                Row(children: [
                  Expanded(
                    child: Text(
                      'Отложить в цель',
                      style: Theme.of(context)
                          .textTheme
                          .titleLarge
                          ?.copyWith(fontWeight: FontWeight.w800),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ]),
                const SizedBox(height: 4),
                Text(
                  goal.name,
                  style:
                      TextStyle(color: goal.color, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  _appLanguage == AppLanguage.english
                      ? 'Left to save: ${_money(remaining)} $_displayCurrency'
                      : 'Осталось накопить: ${_money(remaining)} $_displayCurrency',
                  style: const TextStyle(color: _muted, fontSize: 12),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _amount,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [_moneyInputFormatter],
                  autofocus: true,
                  style: const TextStyle(
                      fontSize: 28, fontWeight: FontWeight.w800),
                  decoration: const InputDecoration(
                    prefixIcon: _CurrencyInputPrefix(),
                    prefixIconConstraints:
                        BoxConstraints(minWidth: 30, minHeight: 0),
                    hintText: '0,00',
                    border: UnderlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 22),
                AccountChoiceGroup(
                  label: 'Списать со счёта',
                  accounts: widget.accounts,
                  selected: _account,
                  onChanged: (account) => setState(() => _account = account),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Сумма уменьшит остаток счёта и прибавится к накопленному. В расходы она не попадёт.',
                  style: TextStyle(color: _muted, fontSize: 12, height: 1.4),
                ),
                const SizedBox(height: 23),
                _SheetValidationMessage(_error),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _save,
                    style: FilledButton.styleFrom(
                      backgroundColor: _amber,
                      foregroundColor: _navy,
                      padding: const EdgeInsets.symmetric(vertical: 17),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Отложить',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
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
