final _fiscalFields = RegExp(r'^(?:[a-z]+=[\d.T]+&){5}[a-z]+=[\d.T]+$');
final _fiscalDate = RegExp(r'^(\d{4})(\d{2})(\d{2})T\d{4}(?:\d{2})?$');
final _fiscalTotal = RegExp(r'^\d{1,12}\.\d{2}$');
final _fiscalDigits = RegExp(r'^\d+$');

double? parseFiscalReceiptCode(String payload) {
  final code = payload.trim();
  if (code.length > 200 || !_fiscalFields.hasMatch(code)) return null;
  final fields = Uri.splitQueryString(code);
  if (fields['n'] != '1' ||
      !['fn', 'i', 'fp']
          .every((key) => _fiscalDigits.hasMatch(fields[key] ?? ''))) {
    return null;
  }
  final match = _fiscalDate.firstMatch(fields['t'] ?? '');
  final total = fields['s'] ?? '';
  if (match == null || !_fiscalTotal.hasMatch(total)) return null;
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final date = DateTime(year, month, day);
  final amount = double.parse(total);
  if (year < 1900 ||
      date.year != year ||
      date.month != month ||
      date.day != day ||
      amount <= 0) {
    return null;
  }
  return amount;
}

final _receiptTotals = [
  RegExp(
    r'^\s*[*#=]?\s*(?:к\s+оплате|да\s+аплаты|amount\s+due|total\s+due|grand\s+total|итого\s+к\s+оплате|всего\s+к\s+оплате|усяго\s+да\s+аплаты)(?=$|[\s:=$€₽\d])',
    caseSensitive: false,
  ),
  RegExp(
    r'^\s*[*#=]?\s*(?:итого|итог|iтогo|всего|усяго|разам|total)(?=$|[\s:=$€₽\d])',
    caseSensitive: false,
  ),
];
final _receiptNonTotals = RegExp(
  r'ндс|пдв|vat|tax|discount|скидк|зніжк|эконом|позиц|товар|единиц|subtotal',
  caseSensitive: false,
);
final _receiptMoney = RegExp(
  r'(?<![\d.,:/-])(?:\d{1,3}(?:[ \u00a0\u202f.,]\d{3})+|\d+)[.,]\d{2}(?![\d.,:/-])',
);
final _receiptAmountLine = RegExp(
  r'^\s*[:=]?\s*[$€₽]?\s*(\d+)\s*(?:BYN|RUB|USD|EUR|руб\.?)?\s*$',
  caseSensitive: false,
);
final _receiptCurrency = RegExp(
  r'^[\s:=$€₽]*(?:BYN|RUB|USD|EUR|руб\.?)?[\s$€₽]*$',
  caseSensitive: false,
);
final _receiptFooter = RegExp(
  r'дополнительная\s+информационная\s+часть|рекламная\s+игра',
  caseSensitive: false,
);
final _cashPaid = RegExp(
    r'^(?:наличными|наличные|гатоўкай|cash(?: tendered)?)(?=$|[\s:])',
    caseSensitive: false);
final _change =
    RegExp(r'^(?:сдача|рэшта|change)(?=$|[\s:])', caseSensitive: false);
final _otherPayment = RegExp(r'^(?:безналичными|картой|карта|card)(?=$|[\s:])',
    caseSensitive: false);
final _emptyValue = RegExp(r'^[:=\s]*$');

double? parseReceiptAmount(String text) {
  final lines = text
      .split(RegExp(r'[\r\n]+'))
      .map((line) => line.trim())
      .where((line) => line.isNotEmpty)
      .takeWhile((line) => !_receiptFooter.hasMatch(line))
      .toList();

  double? amount;
  for (final totalLabel in _receiptTotals) {
    for (var index = lines.length - 1; index >= 0; index--) {
      final match = totalLabel.firstMatch(lines[index]);
      if (match == null || _receiptNonTotals.hasMatch(lines[index])) continue;
      final value = _amountAfterLabel(lines, index, match.end);
      if (value != null && value > 0) {
        amount = value;
        break;
      }
    }
    if (amount != null) break;
  }

  // An intact cash breakdown can recover an unreadable total. If two decimal
  // values disagree, leave the amount for the user to verify.
  final cash = _cashReceiptAmount(lines);
  if (cash != null) {
    if (amount == null) {
      amount = cash;
    } else if ((amount * 100).round() != (cash * 100).round()) {
      amount = null;
    }
  }

  return amount;
}

double? _amountAfterLabel(List<String> lines, int index, int end) {
  final tail = lines[index].substring(end);
  return _receiptAmount(tail) ??
      (_emptyValue.hasMatch(tail) && index + 1 < lines.length
          ? _receiptAmount(lines[index + 1], standalone: true)
          : null);
}

double? _cashReceiptAmount(List<String> lines) {
  if (lines.any(_otherPayment.hasMatch)) return null;
  for (var index = 0; index < lines.length; index++) {
    final cashLabel = _cashPaid.firstMatch(lines[index]);
    if (cashLabel == null) continue;
    final cash = _amountAfterLabel(lines, index, cashLabel.end);
    if (cash == null) continue;
    // Cash and change are adjacent, allowing for values on separate lines.
    for (var next = index + 1;
        next < lines.length && next <= index + 3;
        next++) {
      final label = _change.firstMatch(lines[next]);
      if (label == null) continue;
      final change = _amountAfterLabel(lines, next, label.end);
      if (change != null && cash > change) {
        return ((cash * 100).round() - (change * 100).round()) / 100;
      }
    }
  }
  return null;
}

double? _receiptAmount(String text, {bool standalone = false}) {
  final decimal = _receiptMoney.allMatches(text).lastOrNull;
  if (decimal != null) {
    if (standalone &&
        !_receiptCurrency
            .hasMatch(text.replaceRange(decimal.start, decimal.end, ''))) {
      return null;
    }
    final raw = decimal[0]!;
    final digits =
        raw.substring(0, raw.length - 3).replaceAll(RegExp(r'\D'), '');
    final cents = raw.substring(raw.length - 2);
    final value = double.tryParse('$digits.$cents');
    return value != null && value.isFinite ? value : null;
  }
  // A bare OCR number such as "88" might be the tail of "8.88".
  // Only accept whole units if the currency is printed next to them.
  if (!RegExp(r'(?:BYN|RUB|USD|EUR|руб\.?|[$€₽])', caseSensitive: false)
      .hasMatch(text)) {
    return null;
  }
  final integer = _receiptAmountLine.firstMatch(text)?[1];
  if (integer == null) return null;
  final value = double.tryParse(integer);
  return value != null && value.isFinite ? value : null;
}
