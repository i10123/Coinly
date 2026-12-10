part of '../main.dart';

Future<T?> _showCoinlySheet<T>(
  BuildContext context,
  WidgetBuilder builder, {
  bool dismissible = true,
  bool smoothKeyboard = false,
  bool scrollContent = true,
  AnimationStyle? animationStyle,
}) {
  final contents = Builder(builder: builder);
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    showDragHandle: dismissible,
    barrierColor: _navy.withValues(alpha: .64),
    sheetAnimationStyle: MediaQuery.disableAnimationsOf(context)
        ? AnimationStyle.noAnimation
        : animationStyle ??
            const AnimationStyle(
              duration: Duration(milliseconds: 290),
              reverseDuration: Duration(milliseconds: 220),
            ),
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
    ),
    clipBehavior: Clip.antiAlias,
    backgroundColor: Theme.of(context).colorScheme.surface,
    builder: (context) {
      final reserveNavigationBar = smoothKeyboard &&
          Theme.of(context).platform == TargetPlatform.android &&
          !MediaQuery.disableAnimationsOf(context);
      final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;
      final padding = EdgeInsets.fromLTRB(20, dismissible ? 0 : 18, 20, 24);
      final content = SafeArea(
        top: false,
        bottom: !reserveNavigationBar,
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * .8),
          child: scrollContent
              ? SingleChildScrollView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  padding: padding,
                  child: contents,
                )
              : Padding(padding: padding, child: contents),
        ),
      );
      return Padding(
        padding: EdgeInsets.only(
          bottom: reserveNavigationBar
              ? math.max(
                  keyboardHeight, MediaQuery.viewPaddingOf(context).bottom)
              : keyboardHeight,
        ),
        child: content,
      );
    },
  );
}

class _SheetHeading extends StatelessWidget {
  const _SheetHeading({
    required this.title,
    required this.icon,
    this.color = _iris,
    this.onClose,
  });

  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          _OptionIcon(icon: icon, color: color, size: 46),
          const SizedBox(width: 12),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: 23,
                      fontWeight: FontWeight.w800,
                    ),
              ),
            ),
          ),
          if (onClose != null)
            IconButton.filledTonal(
              onPressed: onClose,
              style: IconButton.styleFrom(
                foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
              icon: const Icon(Icons.close_rounded),
              tooltip: _tr('Закрыть'),
            ),
        ],
      );
}

Future<bool?> _confirmCoinlyAction(
  BuildContext context, {
  required String title,
  required String confirmLabel,
  String? description,
  String cancelLabel = 'Отмена',
  IconData icon = Icons.info_outline_rounded,
  bool destructive = false,
  bool dismissible = true,
}) =>
    _showCoinlySheet<bool>(
      context,
      (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(
            title: title,
            icon: icon,
            color: destructive ? _coral : _iris,
          ),
          if (description != null) ...[
            const SizedBox(height: 12),
            Text(
              description,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
            ),
          ],
          const SizedBox(height: 20),
          _SheetPrimaryButton(
            label: confirmLabel,
            color: destructive ? _coral : _iris,
            onPressed: () => Navigator.pop(context, true),
          ),
          const SizedBox(height: 4),
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            style: TextButton.styleFrom(
              foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            child: Text(cancelLabel),
          ),
        ],
      ),
      dismissible: dismissible,
    );

Future<String?> _showCategoryNameSheet(
  BuildContext context,
  String? initial,
  Iterable<String> existingNames,
) {
  var name = initial ?? '';
  String? error;
  final names = existingNames.map((value) => value.toLowerCase()).toSet();
  return _showCoinlySheet<String>(
    context,
    (context) => StatefulBuilder(
      builder: (context, setState) {
        void save(String value) {
          final trimmed = value.trim();
          final message = trimmed.isEmpty
              ? 'Введите название'
              : names.contains(trimmed.toLowerCase())
                  ? 'Категория с таким названием уже есть'
                  : null;
          if (message == null) {
            Navigator.pop(context, trimmed);
          } else {
            setState(() => error = message);
          }
        }

        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _SheetHeading(
              title: initial == null ? 'Новая категория' : 'Название категории',
              icon: Icons.sell_outlined,
              onClose: () => Navigator.pop(context),
            ),
            const SizedBox(height: 16),
            TextFormField(
              autofocus: true,
              initialValue: name,
              decoration: InputDecoration(
                hintText: _tr('Например, Обучение'),
                errorText: error == null ? null : _tr(error!),
                errorMaxLines: 3,
              ),
              textInputAction: TextInputAction.done,
              onChanged: (value) {
                name = value;
                if (error != null) setState(() => error = null);
              },
              onFieldSubmitted: save,
            ),
            const SizedBox(height: 16),
            _SheetPrimaryButton(
                label: 'Сохранить', onPressed: () => save(name)),
          ],
        );
      },
    ),
  );
}

class _SheetOption extends StatelessWidget {
  const _SheetOption({
    required this.label,
    required this.icon,
    required this.color,
    required this.onTap,
    this.leading,
    this.detail,
    this.trailing,
  });

  final Widget label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  final Widget? leading;
  final Widget? detail;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Material(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        shape: _panelShape(context, radius: 16),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          onTap: onTap,
          leading: leading ?? _OptionIcon(icon: icon, color: color),
          title: label,
          subtitle: detail,
          trailing: trailing ?? const Icon(Icons.chevron_right_rounded),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
}

// Saved accounts and transactions use Material Icons code points.
Icon _interfaceIcon(IconData icon, Color color,
    {required double size, double fill = 0}) {
  final symbol = switch (icon) {
    Icons.account_balance_rounded => Symbols.account_balance_rounded,
    Icons.account_balance_wallet_outlined ||
    Icons.account_balance_wallet_rounded =>
      Symbols.account_balance_wallet_rounded,
    Icons.celebration_rounded => Symbols.celebration_rounded,
    Icons.credit_card_rounded => Symbols.credit_card_rounded,
    Icons.directions_car_rounded => Symbols.directions_car_rounded,
    Icons.favorite_rounded => Symbols.favorite_rounded,
    Icons.home_rounded => Symbols.home_rounded,
    Icons.local_cafe_rounded => Symbols.local_cafe_rounded,
    Icons.local_taxi_rounded => Symbols.local_taxi_rounded,
    Icons.music_note_rounded => Symbols.music_note_rounded,
    Icons.north_east_rounded => Symbols.north_east_rounded,
    Icons.payments_rounded => Symbols.payments_rounded,
    Icons.receipt_long_outlined ||
    Icons.receipt_long_rounded =>
      Symbols.receipt_long_rounded,
    Icons.savings_outlined || Icons.savings_rounded => Symbols.savings_rounded,
    Icons.sell_outlined || Icons.sell_rounded => Symbols.sell_rounded,
    Icons.shopping_bag_rounded => Symbols.shopping_bag_rounded,
    Icons.shopping_basket_rounded => Symbols.shopping_basket_rounded,
    Icons.south_west_rounded => Symbols.south_west_rounded,
    Icons.sports_esports_rounded => Symbols.sports_esports_rounded,
    Icons.swap_horiz_rounded => Symbols.swap_horiz_rounded,
    Icons.work_rounded => Symbols.work_rounded,
    _ => icon,
  };
  return Icon(symbol, size: size, color: color, fill: fill);
}

class _OptionIcon extends StatelessWidget {
  const _OptionIcon({required this.icon, required this.color, this.size = 38});

  final IconData icon;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    final accent = _accentFor(context, color);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: accent.withValues(alpha: .09),
        borderRadius: BorderRadius.circular(size * .32),
      ),
      child: _interfaceIcon(icon, accent, size: size * .57),
    );
  }
}

Future<BudgetAccount?> _pickCoinlyAccount(
  BuildContext context,
  List<BudgetAccount> accounts,
  BudgetAccount? selected,
) {
  FocusScope.of(context).unfocus();
  return _showCoinlySheet<BudgetAccount>(
      context,
      (context) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _SheetHeading(
                title: 'Выберите счёт',
                icon: Icons.account_balance_wallet_outlined,
                onClose: () => Navigator.pop(context),
              ),
              const SizedBox(height: 16),
              for (final account in accounts)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _SheetOption(
                    label: material.Text(account.name),
                    detail: MoneyText(_money(account.balance)),
                    icon: account.icon,
                    color: account.color,
                    trailing: account == selected
                        ? Icon(Icons.check_circle_rounded,
                            color: Theme.of(context).colorScheme.primary)
                        : const SizedBox.shrink(),
                    onTap: () => Navigator.pop(context, account),
                  ),
                ),
            ],
          ));
}

class _SheetValidationMessage extends StatelessWidget {
  const _SheetValidationMessage(this.message);

  final String? message;

  @override
  Widget build(BuildContext context) => switch (message) {
        final text? => Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Semantics(
              liveRegion: true,
              child: Text(
                text,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ),
          ),
        null => const SizedBox.shrink(),
      };
}

class _SheetPrimaryButton extends StatelessWidget {
  const _SheetPrimaryButton({
    required this.label,
    required this.onPressed,
    this.color = _iris,
  });

  final String label;
  final VoidCallback? onPressed;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final accent = color == _iris ? colors.primary : _accentFor(context, color);
    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        style: FilledButton.styleFrom(
          backgroundColor: accent,
          foregroundColor:
              color == _iris ? colors.onPrimary : _onAccent(accent),
          minimumSize: const Size.fromHeight(50),
        ),
        onPressed: onPressed,
        child: Text(label),
      ),
    );
  }
}
