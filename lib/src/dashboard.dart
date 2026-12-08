part of '../main.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.balance,
    required this.transactions,
    required this.accounts,
    required this.goals,
    required this.quickExpenses,
    required this.categories,
    required this.onOpenDebts,
    required this.scrollController,
    required this.onAdd,
    required this.onAccountTap,
    required this.onAddQuickExpense,
    required this.onRunQuickExpense,
    required this.onAddGoal,
    required this.onEditGoal,
    required this.onShowAll,
    required this.onShowAccounts,
    required this.onSettings,
    this.onDepositGoal,
    this.tourBalanceKey,
    this.tourAccountsKey,
    this.tourActionsKey,
  });
  final double balance;
  final List<MoneyTransaction> transactions;
  final List<BudgetAccount> accounts;
  final List<SavingsGoal> goals;
  final List<QuickExpense> quickExpenses;
  final List<FinanceCategory> categories;
  final ValueChanged<DebtDirection> onOpenDebts;
  final ScrollController scrollController;
  final ValueChanged<TransactionKind> onAdd;
  final ValueChanged<BudgetAccount> onAccountTap;
  final VoidCallback onAddQuickExpense;
  final ValueChanged<QuickExpense> onRunQuickExpense;
  final VoidCallback onAddGoal;
  final ValueChanged<SavingsGoal> onEditGoal;
  final ValueChanged<SavingsGoal>? onDepositGoal;
  final VoidCallback onShowAll;
  final VoidCallback onShowAccounts;
  final VoidCallback onSettings;
  final GlobalKey? tourBalanceKey, tourAccountsKey, tourActionsKey;

  @override
  Widget build(BuildContext context) {
    final month = analyticsRange(AnalyticsPeriod.month, DateTime.now());
    final monthTransactions =
        transactions.where((item) => month.contains(_dateOf(item)));
    final recent = _transactionsNewestFirst(
      transactions.where((item) => item.movesMoney),
    ).take(3);
    final (:income, :expense) = _incomeAndExpenses(monthTransactions);
    final accountNames = {for (final account in accounts) account.name};
    double? monthChange;
    for (final transaction in monthTransactions) {
      for (final delta in _transactionAccountDeltas(transaction).entries) {
        if (accountNames.contains(delta.key)) {
          monthChange = (monthChange ?? 0) + delta.value;
        }
      }
    }
    return PageFrame(
      controller: scrollController,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _TopLine(onSettings: onSettings),
          const SizedBox(height: 20),
          BalanceGoalsCarousel(
            key: tourBalanceKey,
            balance: balance,
            monthChange: monthChange,
            goals: goals,
            onShowAccounts: onShowAccounts,
            onAddGoal: onAddGoal,
            onEditGoal: onEditGoal,
            onDepositGoal: onDepositGoal,
          ),
          const SizedBox(height: 16),
          _SectionTitle(title: 'Счета', action: ''),
          const SizedBox(height: 8),
          KeyedSubtree(
            key: tourAccountsKey,
            child: accounts.isEmpty
                ? _CreateFirstAccountButton(onPressed: onShowAccounts)
                : AccountsOverview(
                    accounts: accounts, onAccountTap: onAccountTap),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: MiniStat(
                  label: 'Доходы',
                  value: '+ ${_money(income)}',
                  icon: Icons.north_east_rounded,
                  color: _mint,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: MiniStat(
                  label: 'Расходы',
                  value: '− ${_money(expense)}',
                  icon: Icons.south_west_rounded,
                  color: _coral,
                ),
              ),
            ],
          ),
          const SizedBox(height: 26),
          _QuickExpenseStrip(
            templates: quickExpenses,
            categories: categories,
            onAdd: onAddQuickExpense,
            onTap: onRunQuickExpense,
          ),
          const SizedBox(height: 12),
          Row(
            key: tourActionsKey,
            children: [
              Expanded(
                child: ActionTile(
                  icon: Icons.remove_rounded,
                  text: 'Расход',
                  color: _coral,
                  onTap: () => onAdd(TransactionKind.expense),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ActionTile(
                  icon: Icons.add_rounded,
                  text: 'Доход',
                  color: _mint,
                  onTap: () => onAdd(TransactionKind.income),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ActionTile(
                  icon: Icons.swap_horiz_rounded,
                  text: 'Перевод',
                  color: _amber,
                  onTap: () => onAdd(TransactionKind.transfer),
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          _DebtDashboardCards(transactions: transactions, onOpen: onOpenDebts),
          const SizedBox(height: 24),
          _SectionTitle(
            title: 'Последние операции',
            action: 'Все',
            onTap: onShowAll,
          ),
          const SizedBox(height: 8),
          for (final item in recent) TransactionTile(item: item),
        ],
      ),
    );
  }
}

class _TopLine extends StatelessWidget {
  const _TopLine({required this.onSettings});
  final VoidCallback onSettings;
  @override
  Widget build(BuildContext context) => Row(
        children: [
          SizedBox(
            width: 42,
            height: 42,
            child: ClipOval(
              child: Image.asset(
                'assets/images/coinly_logo.jpg',
                fit: BoxFit.cover,
              ),
            ),
          ),
          const SizedBox(width: 11),
          const Expanded(
            child: Text(
              'Coinly',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontWeight: FontWeight.w800, fontSize: 20),
            ),
          ),
          IconButton(
            onPressed: onSettings,
            tooltip: _tr('Настройки'),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      );
}

class BalanceCard extends StatefulWidget {
  const BalanceCard(
      {super.key,
      required this.balance,
      required this.monthChange,
      required this.onShowAccounts});
  final double balance;
  final double? monthChange;
  final VoidCallback onShowAccounts;
  @override
  State<BalanceCard> createState() => _BalanceCardState();
}

class _BalanceCardState extends State<BalanceCard>
    with AutomaticKeepAliveClientMixin<BalanceCard> {
  bool visible = true;

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final monthChange = widget.monthChange;
    final english = _appLanguage == AppLanguage.english;
    final monthLabel =
        english ? 'in accounts this month' : 'по счетам за месяц';
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = colors.primary;
    return _SummaryCard(
      accent: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Общий баланс',
                  style: theme.textTheme.labelLarge?.copyWith(color: accent),
                ),
              ),
              IconButton(
                onPressed: () => setState(() => visible = !visible),
                tooltip: _tr(visible ? 'Скрыть баланс' : 'Показать баланс'),
                icon: Icon(
                  visible
                      ? Icons.visibility_outlined
                      : Icons.visibility_off_outlined,
                  size: 19,
                ),
                color: colors.onSurfaceVariant,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: _motionDuration(context, _quickMotion),
              switchInCurve: _motionCurve,
              layoutBuilder: (currentChild, _) =>
                  currentChild ?? const SizedBox.shrink(),
              transitionBuilder: (child, animation) =>
                  FadeTransition(opacity: animation, child: child),
              child: Align(
                alignment: Alignment.centerLeft,
                key: ValueKey(visible),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: MoneyText(
                    visible ? _money(widget.balance) : '••••••',
                    style: theme.textTheme.headlineLarge?.copyWith(
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.25,
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Flexible(
                child: Tooltip(
                  message: english
                      ? 'Monthly change in account balances. Goal contributions and debts that move money affect this total. Transfers between your accounts cancel out.'
                      : 'Изменение остатков на счетах за месяц. Пополнения целей и движения денег по долгам меняют итог. Переводы между своими счетами взаимно компенсируются.',
                  child: _Pill(
                    icon: switch (monthChange) {
                      null => Icons.hourglass_empty_rounded,
                      >= 0 => Icons.trending_up_rounded,
                      _ => Icons.trending_down_rounded,
                    },
                    text: monthChange == null
                        ? 'Нет операций за месяц'
                        : '${monthChange >= 0 ? '+' : '−'}${_money(monthChange.abs())} $monthLabel',
                    color: monthChange == null
                        ? colors.onSurfaceVariant
                        : _accentFor(
                            context, monthChange >= 0 ? _mint : _coral),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton.filledTonal(
                onPressed: widget.onShowAccounts,
                tooltip: _tr('Счета'),
                icon: const Icon(Icons.arrow_outward_rounded, size: 19),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class BalanceGoalsCarousel extends StatefulWidget {
  const BalanceGoalsCarousel({
    super.key,
    required this.balance,
    required this.monthChange,
    required this.goals,
    required this.onShowAccounts,
    required this.onAddGoal,
    required this.onEditGoal,
    this.onDepositGoal,
  });

  final double balance;
  final double? monthChange;
  final List<SavingsGoal> goals;
  final VoidCallback onShowAccounts;
  final VoidCallback onAddGoal;
  final ValueChanged<SavingsGoal> onEditGoal;
  final ValueChanged<SavingsGoal>? onDepositGoal;

  @override
  State<BalanceGoalsCarousel> createState() => _BalanceGoalsCarouselState();
}

class _BalanceGoalsCarouselState extends State<BalanceGoalsCarousel> {
  final _controller = PageController();
  var _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final count = math.max(2, widget.goals.length + 1);
    if (_page >= count) _page = count - 1;
    final colors = Theme.of(context).colorScheme;
    final textGrowth =
        math.max(0.0, MediaQuery.textScalerOf(context).scale(16) - 16);
    return SizedBox(
      height: 220 + textGrowth * 4,
      child: Stack(
        children: [
          Positioned.fill(
            bottom: 19,
            child: PageView.builder(
              controller: _controller,
              itemCount: count,
              onPageChanged: (page) => setState(() => _page = page),
              itemBuilder: (context, index) {
                if (index == 0) {
                  return BalanceCard(
                    balance: widget.balance,
                    monthChange: widget.monthChange,
                    onShowAccounts: widget.onShowAccounts,
                  );
                }
                if (widget.goals.isEmpty) {
                  return _EmptyGoalsCard(onAddGoal: widget.onAddGoal);
                }
                final goal = widget.goals[index - 1];
                return _SavingsGoalCard(
                  goal: goal,
                  onTap: () => widget.onEditGoal(goal),
                  onAddGoal: widget.onAddGoal,
                  onDeposit: widget.onDepositGoal == null
                      ? null
                      : () => widget.onDepositGoal!(goal),
                );
              },
            ),
          ),
          Positioned(
            bottom: 4,
            left: 0,
            right: 0,
            child: Semantics(
              label: _appLanguage == AppLanguage.english
                  ? 'Slide ${_page + 1} of $count'
                  : 'Слайд ${_page + 1} из $count',
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  count,
                  (index) => AnimatedContainer(
                    duration: _motionDuration(context, _quickMotion),
                    curve: _motionCurve,
                    width: index == _page ? 17 : 6,
                    height: 6,
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(
                      color: index == _page
                          ? colors.primary
                          : colors.outlineVariant,
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyGoalsCard extends StatelessWidget {
  const _EmptyGoalsCard({required this.onAddGoal});

  final VoidCallback onAddGoal;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final accent = _accentFor(context, _mint);
    return Material(
      color: theme.colorScheme.surface,
      shape: _panelShape(context, radius: 22),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onAddGoal,
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _OptionIcon(icon: Icons.savings_outlined, color: accent),
              const SizedBox(height: 8),
              Text('Первая цель накопления',
                  style: theme.textTheme.titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Flexible(
                child: Text(
                  'Добавьте сумму и следите за прогрессом здесь.',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(height: 8),
              Text('Добавить цель',
                  style: theme.textTheme.labelLarge?.copyWith(color: accent)),
            ],
          ),
        ),
      ),
    );
  }
}

class _SavingsGoalCard extends StatelessWidget {
  const _SavingsGoalCard({
    required this.goal,
    required this.onTap,
    required this.onAddGoal,
    this.onDeposit,
  });

  final SavingsGoal goal;
  final VoidCallback onTap;
  final VoidCallback onAddGoal;
  final VoidCallback? onDeposit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final accent = _accentFor(context, goal.color);
    final progress = goal.progress;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      child: _SummaryCard(
        accent: accent,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Expanded(
                child: Text(
                  'Цель накопления',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelLarge?.copyWith(color: accent),
                ),
              ),
              IconButton(
                onPressed: onAddGoal,
                tooltip: _tr('Добавить цель накопления'),
                icon: const Icon(Icons.add_rounded, size: 19),
                visualDensity: VisualDensity.compact,
              ),
              Text('${(progress * 100).round()}%',
                  style: theme.textTheme.labelLarge?.copyWith(color: accent)),
            ]),
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: material.Text(
                  goal.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
            ),
            const SizedBox(height: 8),
            BudgetBar(value: progress, color: accent),
            const SizedBox(height: 5),
            Row(children: [
              Expanded(
                child: FittedBox(
                  alignment: AlignmentDirectional.centerStart,
                  fit: BoxFit.scaleDown,
                  child: Row(children: [
                    MoneyText(_money(goal.saved),
                        style: const TextStyle(fontWeight: FontWeight.w800)),
                    Text(' из ',
                        style: TextStyle(color: colors.onSurfaceVariant)),
                    MoneyText(_money(goal.target),
                        style: TextStyle(color: colors.onSurfaceVariant)),
                  ]),
                ),
              ),
              if (onDeposit != null)
                IconButton.filledTonal(
                  tooltip: _tr('Пополнить цель'),
                  onPressed: onDeposit,
                  icon: const Icon(Icons.savings_outlined, size: 19),
                ),
              IconButton(
                tooltip: _tr('Редактировать цель'),
                onPressed: onTap,
                icon: const Icon(Icons.edit_outlined, size: 19),
              ),
            ]),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.icon, required this.text, required this.color});
  final IconData icon;
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: color.withValues(alpha: .13),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 15, color: color),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                text,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: color,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
      );
}

class AccountsOverview extends StatefulWidget {
  const AccountsOverview({
    super.key,
    required this.accounts,
    required this.onAccountTap,
  });
  final List<BudgetAccount> accounts;
  final ValueChanged<BudgetAccount> onAccountTap;

  @override
  State<AccountsOverview> createState() => _AccountsOverviewState();
}

class _CreateFirstAccountButton extends StatelessWidget {
  const _CreateFirstAccountButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: onPressed,
          icon: const Icon(Icons.account_balance_wallet_outlined),
          label: const Text('Создать первый счёт'),
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(18),
            ),
          ),
        ),
      );
}

class _AccountsOverviewState extends State<AccountsOverview> {
  final _pageController = PageController();
  var _pageIndex = 0;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Widget _accountRow(int start, int count) => Row(
        children: [
          for (var index = start; index < start + count; index++) ...[
            if (index > start) const SizedBox(width: 10),
            Expanded(
              child: PressScale(
                radius: 20,
                onTap: () => widget.onAccountTap(widget.accounts[index]),
                child: _AccountOverviewCard(account: widget.accounts[index]),
              ),
            ),
          ],
        ],
      );

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textGrowth =
        math.max(0.0, MediaQuery.textScalerOf(context).scale(14) - 14);
    final cardHeight = 114 + textGrowth * 3;
    return LayoutBuilder(builder: (context, constraints) {
      final perPage = constraints.maxWidth < 320 || textGrowth > 4 ? 2 : 3;
      final pageCount = (widget.accounts.length / perPage).ceil();
      if (pageCount <= 1) {
        return SizedBox(
          height: cardHeight,
          child: _accountRow(0, widget.accounts.length),
        );
      }
      final selected = math.min(_pageIndex, pageCount - 1);
      return Column(children: [
        SizedBox(
          height: cardHeight,
          child: PageView.builder(
            controller: _pageController,
            itemCount: pageCount,
            onPageChanged: (index) => setState(() => _pageIndex = index),
            itemBuilder: (context, page) {
              final start = page * perPage;
              final count = math.min(perPage, widget.accounts.length - start);
              return _accountRow(start, count);
            },
          ),
        ),
        const SizedBox(height: 10),
        Semantics(
          label: 'Страница счетов ${selected + 1} из $pageCount',
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              pageCount,
              (index) => AnimatedContainer(
                duration: _motionDuration(context, _quickMotion),
                curve: _motionCurve,
                width: index == selected ? 16 : 5,
                height: 5,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: index == selected
                      ? colors.primary
                      : colors.outlineVariant,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ),
      ]);
    });
  }
}

class _AccountOverviewCard extends StatelessWidget {
  const _AccountOverviewCard({required this.account});
  final BudgetAccount account;

  @override
  Widget build(BuildContext context) => _Card(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _OptionIcon(icon: account.icon, color: account.color),
          const SizedBox(height: 6),
          Expanded(
            child: material.Text(
              account.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  fontSize: 12, height: 1.25, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(height: 3),
          SizedBox(
            width: double.infinity,
            child: FittedBox(
              alignment: Alignment.centerLeft,
              fit: BoxFit.scaleDown,
              child: MoneyText(_money(account.balance),
                  style: const TextStyle(
                      fontWeight: FontWeight.w800, fontSize: 14)),
            ),
          ),
        ]),
      );
}

class MiniStat extends StatelessWidget {
  const MiniStat({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });
  final String label, value;
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => _Card(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _OptionIcon(icon: icon, color: color),
            const SizedBox(height: 9),
            _Total(text: label, amount: value, color: color),
          ],
        ),
      );
}

class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.text,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String text;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => PressScale(
        onTap: onTap,
        radius: 20,
        child: _Card(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
          child: Column(
            children: [
              _OptionIcon(icon: icon, color: color),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  text,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
      );
}

class _Total extends StatelessWidget {
  const _Total({required this.text, required this.amount, required this.color});
  final String text, amount;
  final Color color;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(text,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        const SizedBox(height: 3),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: MoneyText(amount,
              style: theme.textTheme.titleMedium?.copyWith(
                color: _accentFor(context, color),
                fontWeight: FontWeight.w800,
              )),
        ),
      ],
    );
  }
}
