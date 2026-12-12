import 'dart:convert';

import 'package:coinly/main.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('plain backup restores financial data without security settings',
      () async {
    final data =
        AppData.fromJson({...AppData.empty().toJson(), 'balance': 42.75});
    final bytes =
        await CoinlyBackup.exportPlain(data, DateTime.utc(2026, 12, 12));
    final json = jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>;
    expect(
        json.keys, unorderedEquals(['format', 'version', 'createdAt', 'data']));
    expect(json['format'], CoinlyBackup.format);
    expect(json['version'], 3);
    final restored = AppData.fromJson(json['data'] as Map<String, dynamic>);
    expect(restored.balance, 42.75);
    expect(restored.toJson(), data.toJson());
  });
}
