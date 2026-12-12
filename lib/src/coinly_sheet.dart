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
              icon: const _CoinlyIcon(Icons.close_rounded),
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
          trailing: trailing ?? const _CoinlyIcon(Icons.chevron_right_rounded),
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        ),
      );
}

// Saved accounts and transactions use Material Icons code points.
// Material code points are persisted in existing budgets and backups.
// Translate only at render time so those identifiers stay stable.
class _CoinlyIcon extends StatelessWidget {
  const _CoinlyIcon(this.icon, {this.size, this.color, this.selected = false});
  final IconData icon;
  final double? size;
  final Color? color;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final glyph = switch (icon) {
      Icons.account_balance_rounded => selected ? LucideIcons500.landmark : LucideIcons.landmark,
      Icons.account_balance_wallet_outlined => selected ? LucideIcons500.wallet : LucideIcons.wallet,
      Icons.account_balance_wallet_rounded => selected ? LucideIcons500.wallet : LucideIcons.wallet,
      Icons.add_circle_outline_rounded => selected ? LucideIcons500.circlePlus : LucideIcons.circlePlus,
      Icons.add_rounded => selected ? LucideIcons500.plus : LucideIcons.plus,
      Icons.arrow_downward_rounded => selected ? LucideIcons500.arrowDown : LucideIcons.arrowDown,
      Icons.arrow_forward_rounded => selected ? LucideIcons500.arrowRight : LucideIcons.arrowRight,
      Icons.arrow_outward_rounded => selected ? LucideIcons500.arrowUpRight : LucideIcons.arrowUpRight,
      Icons.arrow_upward_rounded => selected ? LucideIcons500.arrowUp : LucideIcons.arrowUp,
      Icons.bolt_rounded => selected ? LucideIcons500.zap : LucideIcons.zap,
      Icons.calculate_outlined => selected ? LucideIcons500.calculator : LucideIcons.calculator,
      Icons.calendar_month_outlined => selected ? LucideIcons500.calendarDays : LucideIcons.calendarDays,
      Icons.calendar_today_outlined => selected ? LucideIcons500.calendar : LucideIcons.calendar,
      Icons.celebration_rounded => selected ? LucideIcons500.partyPopper : LucideIcons.partyPopper,
      Icons.check_circle_outline_rounded => selected ? LucideIcons500.circleCheck : LucideIcons.circleCheck,
      Icons.check_circle_rounded => selected ? LucideIcons500.circleCheck : LucideIcons.circleCheck,
      Icons.check_rounded => selected ? LucideIcons500.check : LucideIcons.check,
      Icons.chevron_left_rounded => selected ? LucideIcons500.chevronLeft : LucideIcons.chevronLeft,
      Icons.chevron_right_rounded => selected ? LucideIcons500.chevronRight : LucideIcons.chevronRight,
      Icons.circle => selected ? LucideIcons500.circle : LucideIcons.circle,
      Icons.close_rounded => selected ? LucideIcons500.x : LucideIcons.x,
      Icons.content_copy_rounded => selected ? LucideIcons500.copy : LucideIcons.copy,
      Icons.copy_outlined => selected ? LucideIcons500.copy : LucideIcons.copy,
      Icons.credit_card_rounded => selected ? LucideIcons500.creditCard : LucideIcons.creditCard,
      Icons.currency_exchange_rounded => selected ? LucideIcons500.arrowRightLeft : LucideIcons.arrowRightLeft,
      Icons.dark_mode_outlined => selected ? LucideIcons500.moon : LucideIcons.moon,
      Icons.delete_forever_outlined => selected ? LucideIcons500.trash2 : LucideIcons.trash2,
      Icons.delete_outline_rounded => selected ? LucideIcons500.trash2 : LucideIcons.trash2,
      Icons.directions_car_rounded => selected ? LucideIcons500.car : LucideIcons.car,
      Icons.document_scanner_outlined => selected ? LucideIcons500.scanText : LucideIcons.scanText,
      Icons.edit_outlined => selected ? LucideIcons500.pencil : LucideIcons.pencil,
      Icons.expand_more_rounded => selected ? LucideIcons500.chevronDown : LucideIcons.chevronDown,
      Icons.explore_rounded => selected ? LucideIcons500.compass : LucideIcons.compass,
      Icons.favorite_rounded => selected ? LucideIcons500.heart : LucideIcons.heart,
      Icons.file_download_outlined => selected ? LucideIcons500.download : LucideIcons.download,
      Icons.file_upload_outlined => selected ? LucideIcons500.upload : LucideIcons.upload,
      Icons.fingerprint_rounded => selected ? LucideIcons500.fingerprintPattern : LucideIcons.fingerprintPattern,
      Icons.home_rounded => selected ? LucideIcons500.house : LucideIcons.house,
      Icons.hourglass_empty_rounded => selected ? LucideIcons500.hourglass : LucideIcons.hourglass,
      Icons.hourglass_top_rounded => selected ? LucideIcons500.hourglass : LucideIcons.hourglass,
      Icons.info_outline_rounded => selected ? LucideIcons500.info : LucideIcons.info,
      Icons.keyboard_arrow_down_rounded => selected ? LucideIcons500.chevronDown : LucideIcons.chevronDown,
      Icons.keyboard_return_rounded => selected ? LucideIcons500.cornerDownLeft : LucideIcons.cornerDownLeft,
      Icons.language_rounded => selected ? LucideIcons500.globe : LucideIcons.globe,
      Icons.light_mode_outlined => selected ? LucideIcons500.sun : LucideIcons.sun,
      Icons.local_cafe_rounded => selected ? LucideIcons500.coffee : LucideIcons.coffee,
      Icons.local_taxi_rounded => selected ? LucideIcons500.carTaxiFront : LucideIcons.carTaxiFront,
      Icons.lock_open_rounded => selected ? LucideIcons500.lockOpen : LucideIcons.lockOpen,
      Icons.lock_outline_rounded => selected ? LucideIcons500.lockKeyhole : LucideIcons.lockKeyhole,
      Icons.lock_rounded => selected ? LucideIcons500.lockKeyhole : LucideIcons.lockKeyhole,
      Icons.more_horiz_rounded => selected ? LucideIcons500.ellipsis : LucideIcons.ellipsis,
      Icons.music_note_rounded => selected ? LucideIcons500.music : LucideIcons.music,
      Icons.north_east_rounded => selected ? LucideIcons500.arrowUpRight : LucideIcons.arrowUpRight,
      Icons.notifications_none_rounded => selected ? LucideIcons500.bell : LucideIcons.bell,
      Icons.password_rounded => selected ? LucideIcons500.keyRound : LucideIcons.keyRound,
      Icons.payments_rounded => selected ? LucideIcons500.banknote : LucideIcons.banknote,
      Icons.person_outline_rounded => selected ? LucideIcons500.userRound : LucideIcons.userRound,
      Icons.photo_camera_outlined => selected ? LucideIcons500.camera : LucideIcons.camera,
      Icons.photo_library_outlined => selected ? LucideIcons500.images : LucideIcons.images,
      Icons.qr_code_scanner_rounded => selected ? LucideIcons500.scanQrCode : LucideIcons.scanQrCode,
      Icons.receipt_long_outlined => selected ? LucideIcons500.receiptText : LucideIcons.receiptText,
      Icons.receipt_long_rounded => selected ? LucideIcons500.receiptText : LucideIcons.receiptText,
      Icons.remove_rounded => selected ? LucideIcons500.minus : LucideIcons.minus,
      Icons.restore_rounded => selected ? LucideIcons500.history : LucideIcons.history,
      Icons.savings_outlined => selected ? LucideIcons500.piggyBank : LucideIcons.piggyBank,
      Icons.savings_rounded => selected ? LucideIcons500.piggyBank : LucideIcons.piggyBank,
      Icons.schedule_rounded => selected ? LucideIcons500.clock : LucideIcons.clock,
      Icons.search => selected ? LucideIcons500.search : LucideIcons.search,
      Icons.search_off_rounded => selected ? LucideIcons500.searchX : LucideIcons.searchX,
      Icons.search_rounded => selected ? LucideIcons500.search : LucideIcons.search,
      Icons.sell_outlined => selected ? LucideIcons500.tag : LucideIcons.tag,
      Icons.sell_rounded => selected ? LucideIcons500.tag : LucideIcons.tag,
      Icons.settings_outlined => selected ? LucideIcons500.settings2 : LucideIcons.settings2,
      Icons.share_rounded => selected ? LucideIcons500.share2 : LucideIcons.share2,
      Icons.shopping_bag_rounded => selected ? LucideIcons500.shoppingBag : LucideIcons.shoppingBag,
      Icons.shopping_basket_rounded => selected ? LucideIcons500.shoppingBasket : LucideIcons.shoppingBasket,
      Icons.south_west_rounded => selected ? LucideIcons500.arrowDownLeft : LucideIcons.arrowDownLeft,
      Icons.sports_esports_rounded => selected ? LucideIcons500.gamepad2 : LucideIcons.gamepad2,
      Icons.swap_horiz_rounded => selected ? LucideIcons500.arrowLeftRight : LucideIcons.arrowLeftRight,
      Icons.timer_outlined => selected ? LucideIcons500.timer : LucideIcons.timer,
      Icons.trending_down_rounded => selected ? LucideIcons500.trendingDown : LucideIcons.trendingDown,
      Icons.trending_up_rounded => selected ? LucideIcons500.trendingUp : LucideIcons.trendingUp,
      Icons.tune_rounded => selected ? LucideIcons500.slidersHorizontal : LucideIcons.slidersHorizontal,
      Icons.undo_rounded => selected ? LucideIcons500.undo2 : LucideIcons.undo2,
      Icons.visibility_off_outlined => selected ? LucideIcons500.eyeOff : LucideIcons.eyeOff,
      Icons.visibility_outlined => selected ? LucideIcons500.eye : LucideIcons.eye,
      Icons.widgets_outlined => selected ? LucideIcons500.layoutGrid : LucideIcons.layoutGrid,
      Icons.work_rounded => selected ? LucideIcons500.briefcaseBusiness : LucideIcons.briefcaseBusiness,
      _ => icon,
    };
    return Icon(glyph, size: size, color: color);
  }
}

Widget _interfaceIcon(IconData icon, Color color,
    {required double size, bool selected = false}) =>
    _CoinlyIcon(icon, size: size, color: color, selected: selected);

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
                        ? _CoinlyIcon(Icons.check_circle_rounded,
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
