import 'package:coinly/src/receipt_details.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('recovers the Dobronom total from cash paid and change', () {
    final receipt = parseReceiptAmount('''
К ЗЬ ==
л “Гродно” закрытого акциснерного общесть
Доброном/УП. МАКСИМА ГОРЬКОГО, 53
УНП 500000000
Платежный документ
ИТОГО К ОПЛАТЕ 88
Наличными: 100.00
Сдача: 91.12
Кассир 09.12.2026 14:58:45
ДОПОЛНИТЕЛЬНАЯ ИНФОРМАЦИОННАЯ ЧАСТЬ
ИТОГО К ОПЛАТЕ 1000.00
''');
    expect(receipt, 8.88);
  });

  test('leaves uncertain totals empty and preserves printed whole units', () {
    expect(parseReceiptAmount('ИТОГО К ОПЛАТЕ 88'), isNull);
    expect(parseReceiptAmount('ИТОГО К ОПЛАТЕ 88 BYN'), 88);
    expect(
        parseReceiptAmount(
          'ИТОГО К ОПЛАТЕ 88.00\nНаличными 100.00\nСдача 91.12',
        ),
        isNull);
  });

  test('only fiscal purchase codes populate the receipt', () {
    const payload = 't=20261206T1431&s=11.30&fn=123&i=456&fp=789&n=1';
    expect(parseFiscalReceiptCode(payload), 11.30);
    expect(parseFiscalReceiptCode('4601234567893'), isNull);
    expect(parseFiscalReceiptCode('https://example.test/?$payload'), isNull);
    expect(
        parseFiscalReceiptCode(payload.replaceFirst('&n=1', '&n=2')), isNull);
    expect(
        parseFiscalReceiptCode(payload.replaceFirst('1206', '0231')), isNull);
  });

  test('reads the payable total from a Russian receipt', () {
    final receipt = parseReceiptAmount('''
ООО «Магазин у дома»
УНП 190000000
КАССОВЫЙ ЧЕК
06.12.2026 14:31
ИТОГО 1 349,90
К ОПЛАТЕ: 1 209,90 BYN
ИТОГО НДС 201,65
СДАЧА 90,10
''');

    expect(receipt, 1209.90);
  });

  test('reads an English total and a Belarusian total on the next line', () {
    final english = parseReceiptAmount(r'''
Receipt
Store: Market Square
2026-12-05
Total $1,234.56
Total tax $8.91
''');
    final belarusian = parseReceiptAmount('''
Касавы чэк
Магазін «Суседзі»
04.12.26
РАЗАМ:
36,80 BYN
''');
    expect(english, 1234.56);
    expect(belarusian, 36.80);
  });

  test('leaves missing totals empty', () {
    final receipt = parseReceiptAmount('''
Кассовый чек
Дата: 31.02.2026
ИТОГО НДС 1,20
Сдача 3,50
''');

    expect(receipt, isNull);
  });
}
