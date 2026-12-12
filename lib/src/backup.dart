part of '../main.dart';

class CoinlyBackup {
  static const format = 'coinly_backup';
  static const version = 4;
  static const maxBytes = 16 * 1024 * 1024;
  static const _saltLength = 16;
  static final _cipher = cryptography.AesGcm.with256bits();
  static final _kdf = cryptography.Argon2id(
    memory: 32768,
    parallelism: 1,
    iterations: 3,
    hashLength: 32,
  );

  // Version 3 is the existing data-only format. Never include credentials.
  static Future<Uint8List> exportPlain(AppData data, DateTime createdAt) =>
      Isolate.run(() {
        final bytes = utf8.encode(jsonEncode({
          'format': format,
          'version': 3,
          'createdAt': createdAt.toIso8601String(),
          'data': data.toJson(),
        }));
        if (bytes.length > maxBytes) {
          throw const FormatException('Backup is too large');
        }
        return bytes;
      });

  static Future<Uint8List> encrypt(
          Map<String, dynamic> payload, String password) =>
      Isolate.run(() async {
        final clear = utf8.encode(jsonEncode(payload));
        if (clear.length > maxBytes * 3 ~/ 4 - 1024) {
          throw const FormatException('Backup is too large');
        }
        final random = math.Random.secure();
        final salt =
            List<int>.generate(_saltLength, (_) => random.nextInt(256));
        final key =
            await _kdf.deriveKeyFromPassword(password: password, nonce: salt);
        final box = await _cipher.encrypt(clear, secretKey: key);
        return Uint8List.fromList(utf8.encode(jsonEncode({
          'format': format,
          'version': version,
          'salt': base64Encode(salt),
          'content': base64Encode(box.concatenation()),
        })));
      });

  static Future<Map<String, dynamic>?> decrypt(
          Map<String, dynamic> envelope, String password) =>
      Isolate.run(() async {
        final saltText = envelope['salt'];
        final content = envelope['content'];
        if (envelope['format'] != format ||
            envelope['version'] != version ||
            saltText is! String ||
            saltText.length != 24 ||
            content is! String ||
            content.length > maxBytes) {
          throw const FormatException('Invalid Coinly backup');
        }
        final salt = base64Decode(saltText);
        final bytes = base64Decode(content);
        final macLength = _cipher.macAlgorithm.macLength;
        if (salt.length != _saltLength ||
            bytes.length <= _cipher.nonceLength + macLength) {
          throw const FormatException('Invalid Coinly backup');
        }
        final key =
            await _kdf.deriveKeyFromPassword(password: password, nonce: salt);
        final box = cryptography.SecretBox.fromConcatenation(bytes,
            nonceLength: _cipher.nonceLength,
            macLength: macLength,
            copy: false);
        try {
          final clear = await _cipher.decrypt(box, secretKey: key);
          final decoded = jsonDecode(utf8.decode(clear));
          if (decoded is Map<String, dynamic>) return decoded;
          throw const FormatException('Invalid Coinly backup');
        } on cryptography.SecretBoxAuthenticationError {
          return null;
        }
      });
}

typedef _BackupChoice = ({String? password});

Future<_BackupChoice?> _showBackupPasswordSheet(
  BuildContext context, {
  required bool creating,
  bool retry = false,
}) =>
    _showCoinlySheet<_BackupChoice>(
      context,
      (_) => _BackupPasswordSheet(creating: creating, retry: retry),
      smoothKeyboard: true,
      animationStyle: const AnimationStyle(
        duration: Duration(milliseconds: 160),
        reverseDuration: Duration(milliseconds: 100),
      ),
    );

class _BackupPasswordSheet extends StatefulWidget {
  const _BackupPasswordSheet({required this.creating, this.retry = false});

  final bool creating;
  final bool retry;

  @override
  State<_BackupPasswordSheet> createState() => _BackupPasswordSheetState();
}

class _BackupPasswordSheetState extends State<_BackupPasswordSheet> {
  final _form = GlobalKey<FormState>();
  final _password = TextEditingController();
  final _passwordFocus = FocusNode();
  final _confirmationFocus = FocusNode();
  Animation<double>? _openingAnimation;
  bool _plain = false;
  bool _passwordVisible = false;
  bool _confirmationVisible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Start the keyboard transition once the sheet's entrance has finished.
      final animation = ModalRoute.of(context)?.animation;
      if (animation == null || animation.isCompleted) {
        _focusPassword(AnimationStatus.completed);
      } else {
        _openingAnimation = animation..addStatusListener(_focusPassword);
      }
    });
  }

  void _focusPassword(AnimationStatus status) {
    if (status != AnimationStatus.completed) return;
    _openingAnimation?.removeStatusListener(_focusPassword);
    _openingAnimation = null;
    if (!_plain && !_confirmationFocus.hasFocus) _passwordFocus.requestFocus();
  }

  @override
  void dispose() {
    _openingAnimation?.removeStatusListener(_focusPassword);
    _password.dispose();
    _passwordFocus.dispose();
    _confirmationFocus.dispose();
    super.dispose();
  }

  void _submit() {
    if (_plain || _form.currentState!.validate()) {
      final _BackupChoice choice = (password: _plain ? null : _password.text);
      Navigator.pop(context, choice);
    }
  }

  Widget _passwordField({bool confirmation = false}) {
    final visible = confirmation ? _confirmationVisible : _passwordVisible;
    final isLast = confirmation || !widget.creating;
    final theme = Theme.of(context);
    return TextFormField(
      controller: confirmation ? null : _password,
      focusNode: confirmation ? _confirmationFocus : _passwordFocus,
      obscureText: !visible,
      autocorrect: false,
      enableSuggestions: false,
      enableIMEPersonalizedLearning: false,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      keyboardType: TextInputType.visiblePassword,
      textInputAction: isLast ? TextInputAction.done : TextInputAction.next,
      decoration: InputDecoration(
        labelText: _tr(confirmation ? 'Повторите пароль' : 'Пароль'),
        suffixIcon: IconButton(
          style: IconButton.styleFrom(
            foregroundColor: theme.colorScheme.onSurfaceVariant,
          ),
          tooltip: _tr(visible ? 'Скрыть пароль' : 'Показать пароль'),
          icon: _CoinlyIcon(
            visible ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          ),
          onPressed: () => setState(() {
            if (confirmation) {
              _confirmationVisible = !visible;
            } else {
              _passwordVisible = !visible;
            }
          }),
        ),
      ),
      validator: (value) {
        if (confirmation) {
          return value == _password.text ? null : _tr('Пароли не совпадают');
        }
        if (widget.creating && (value?.trim().length ?? 0) < 8) {
          return _tr('Минимум 8 символов');
        }
        return value == null || value.isEmpty ? _tr('Введите пароль') : null;
      },
      onEditingComplete: isLast ? null : _confirmationFocus.requestFocus,
      onFieldSubmitted: isLast ? (_) => _submit() : null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Form(
      key: _form,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SheetHeading(
            title: widget.creating ? 'Новая резервная копия' : 'Пароль копии',
            icon: _plain ? Icons.lock_open_rounded : Icons.lock_outline_rounded,
            onClose: () => Navigator.pop(context),
          ),
          if (widget.creating) ...[
            const SizedBox(height: 12),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              title: const Text('Без пароля'),
              value: _plain,
              onChanged: (value) {
                FocusScope.of(context).unfocus();
                setState(() => _plain = value);
              },
            ),
            Text(
              _plain
                  ? 'Любой, у кого есть файл, сможет прочитать и изменить ваши финансовые данные. Реквизиты карт, настройки и PIN в копию не войдут.'
                  : 'Пароль защищает данные и реквизиты карт. Он понадобится для восстановления.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: _plain ? scheme.error : scheme.onSurfaceVariant,
              ),
            ),
          ] else if (widget.retry) ...[
            const SizedBox(height: 12),
            Semantics(
              liveRegion: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: scheme.error.withValues(alpha: .10),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Text('Пароль неверный или файл повреждён',
                      style: TextStyle(color: scheme.error)),
                ),
              ),
            ),
          ],
          const SizedBox(height: 18),
          if (!_plain) _passwordField(),
          if (widget.creating && !_plain) ...[
            const SizedBox(height: 10),
            _passwordField(confirmation: true),
          ],
          const SizedBox(height: 16),
          _SheetPrimaryButton(
            label: _plain
                ? 'Создать без пароля'
                : widget.creating
                    ? 'Создать копию'
                    : 'Открыть копию',
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
