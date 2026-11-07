part of '../main.dart';

// Smart phrase entry: "кофе 4,5 вчера карта" typed into the comment field
// fills the amount, date, account and the category learned on the device
// from the user's own past comments. Nothing is saved without the user.

class ParsedPhrase {
  const ParsedPhrase({
    this.amount,
    this.date,
    this.account,
    this.category,
    this.tokens = const [],
    this.roles = const [],
  });

  final double? amount;
  final DateTime? date;
  final String? account;
  final String? category;
  final List<String> tokens;
  final List<PhraseRole> roles;

  bool get recognizedAnything =>
      amount != null || date != null || account != null || category != null;

  /// The words left after removing everything recognised.
  String get comment => commentWithout();

  /// The phrase without the parts that were applied to the form. Parts the
  /// user had already set by hand stay in the comment untouched.
  String commentWithout({
    bool amount = true,
    bool date = true,
    bool account = true,
  }) {
    final kept = <String>[];
    for (var index = 0; index < tokens.length; index++) {
      final keep = switch (roles[index]) {
        PhraseRole.word => true,
        PhraseRole.amount || PhraseRole.currency => !amount,
        PhraseRole.date => !date,
        PhraseRole.account => !account,
        // The second half of "1 200" follows the amount.
        PhraseRole.joined => !amount,
      };
      if (keep) kept.add(tokens[index]);
    }
    return kept.join(' ').trim();
  }
}

String _normalizeWord(String word) =>
    word.toLowerCase().replaceAll('ё', 'е').replaceAll(
        RegExp(r'^[^\p{L}\p{N}$€]+|[^\p{L}\p{N}$€]+$', unicode: true), '');

/// A crude stem so that "кофейня" and "кофейни" meet.
String _stem(String word) => word.length > 5 ? word.substring(0, 5) : word;

const _currencyWords = {
  'р',
  'руб',
  'рубль',
  'рублей',
  'рубля',
  'byn',
  'br',
  'бел',
  r'$',
  'usd',
  'долл',
  'долларов',
  '€',
  'eur',
  'евро',
  'rub',
  '₽',
};

const _weekdays = <String, int>{
  'понедельник': DateTime.monday,
  'пн': DateTime.monday,
  'вторник': DateTime.tuesday,
  'вт': DateTime.tuesday,
  'среда': DateTime.wednesday,
  'среду': DateTime.wednesday,
  'ср': DateTime.wednesday,
  'четверг': DateTime.thursday,
  'чт': DateTime.thursday,
  'пятница': DateTime.friday,
  'пятницу': DateTime.friday,
  'пт': DateTime.friday,
  'суббота': DateTime.saturday,
  'субботу': DateTime.saturday,
  'сб': DateTime.saturday,
  'воскресенье': DateTime.sunday,
  'вс': DateTime.sunday,
  'monday': DateTime.monday,
  'tuesday': DateTime.tuesday,
  'wednesday': DateTime.wednesday,
  'thursday': DateTime.thursday,
  'friday': DateTime.friday,
  'saturday': DateTime.saturday,
  'sunday': DateTime.sunday,
};

final _amountPattern = RegExp(r'^(\d+)(?:[.,](\d{1,2}))?([кk])?$');
final _datePattern = RegExp(r'^(\d{1,2})\.(\d{1,2})(?:\.(\d{2}|\d{4}))?$');

/// Word statistics learned from past expenses: real comments and the
/// category names themselves. Rebuilt from history, so it never needs
/// to be stored or backed up.
Map<String, Map<String, double>> _categoryWordModel(
  List<FinanceCategory> categories,
  Iterable<MoneyTransaction> history,
) {
  final model = <String, Map<String, double>>{};
  void add(String text, String category, double weight) {
    for (final raw in text.split(RegExp(r'\s+'))) {
      final word = _normalizeWord(raw);
      if (word.length < 2 ||
          !RegExp(r'^\p{L}+$', unicode: true).hasMatch(word)) {
        continue;
      }
      final counts = model.putIfAbsent(_stem(word), () => {});
      counts[category] = (counts[category] ?? 0) + weight;
    }
  }

  final known = {for (final category in categories) category.name};
  for (final category in categories) {
    add(category.name, category.name, 3);
    final translated = _englishStrings[category.name];
    if (translated != null) add(translated, category.name, 3);
  }
  for (final transaction in history) {
    final category = transaction.categoryName;
    if (category == null ||
        !known.contains(category) ||
        transaction.title == category) {
      continue;
    }
    add(transaction.title, category, 1);
  }
  return model;
}

/// Largest amount the amount field accepts (12 integer digits).
const _maxPhraseAmount = 999999999999.99;

ParsedPhrase parsePhrase(
  String text, {
  required DateTime now,
  List<BudgetAccount> accounts = const [],
  List<FinanceCategory> categories = const [],
  Iterable<MoneyTransaction> history = const [],
}) {
  final source = text.trim();
  if (source.isEmpty) return const ParsedPhrase();
  final tokens = source.split(RegExp(r'\s+'));
  final roles = List<PhraseRole>.filled(tokens.length, PhraseRole.word);
  final normalized = tokens.map(_normalizeWord).toList();

  // 1. Account names, longest first, so "Карта 4821" keeps its digits.
  String? account;
  final byLength = [...accounts]
    ..sort((left, right) => right.name.length.compareTo(left.name.length));
  outer:
  for (final item in byLength) {
    final words = item.name
        .trim()
        .split(RegExp(r'\s+'))
        .map(_normalizeWord)
        .where((word) => word.isNotEmpty)
        .toList();
    if (words.isEmpty) continue;
    for (var start = 0; start + words.length <= tokens.length; start++) {
      var matches = true;
      for (var offset = 0; offset < words.length; offset++) {
        if (normalized[start + offset] != words[offset]) {
          matches = false;
          break;
        }
      }
      if (!matches) continue;
      account = item.name;
      for (var offset = 0; offset < words.length; offset++) {
        roles[start + offset] = PhraseRole.account;
      }
      break outer;
    }
  }

  // 2. Thousands written with a space: "1 200".
  final values = List<String>.of(normalized);
  for (var index = 0; index + 1 < tokens.length; index++) {
    if (roles[index] != PhraseRole.word ||
        roles[index + 1] != PhraseRole.word) {
      continue;
    }
    if (RegExp(r'^\d{1,3}$').hasMatch(values[index]) &&
        RegExp(r'^\d{3}([.,]\d{1,2})?$').hasMatch(values[index + 1])) {
      values[index] = '${values[index]}${values[index + 1]}';
      values[index + 1] = '';
      roles[index + 1] = PhraseRole.joined;
    }
  }

  DateTime? date;
  final today = DateTime(now.year, now.month, now.day);
  final amountCandidates = <(int, double, bool)>[]; // index, value, decimal
  final dateCandidates = <(int, DateTime, bool)>[]; // index, date, explicit
  for (var index = 0; index < tokens.length; index++) {
    if (roles[index] != PhraseRole.word) continue;
    var word = values[index];
    // A currency glued to the number: "4,5р", "5$".
    final glued = RegExp(r'^(\d+(?:[.,]\d{1,2})?[кk]?)(р|руб|byn|\$|€|₽)$')
        .firstMatch(word);
    if (glued != null) word = glued.group(1)!;
    if (word.isEmpty) continue;

    if (_currencyWords.contains(word)) {
      roles[index] = PhraseRole.currency;
      continue;
    }
    DateTime? relative = switch (word) {
      'сегодня' || 'today' => today,
      'вчера' ||
      'yesterday' =>
        DateTime(today.year, today.month, today.day - 1),
      'позавчера' => DateTime(today.year, today.month, today.day - 2),
      _ => null,
    };
    final weekday = _weekdays[word];
    if (weekday != null) {
      relative = DateTime(
          today.year, today.month, today.day - (today.weekday - weekday) % 7);
      if (index > 0 &&
          roles[index - 1] == PhraseRole.word &&
          const {'в', 'во', 'on'}.contains(values[index - 1])) {
        roles[index - 1] = PhraseRole.date;
      }
    }
    if (relative != null) {
      date = relative;
      roles[index] = PhraseRole.date;
      continue;
    }
    final dateMatch = _datePattern.firstMatch(word);
    if (dateMatch != null) {
      final day = int.parse(dateMatch.group(1)!);
      final month = int.parse(dateMatch.group(2)!);
      final yearText = dateMatch.group(3);
      var year = yearText == null
          ? today.year
          : int.parse(yearText) + (yearText.length == 2 ? 2000 : 0);
      if (day >= 1 && day <= 31 && month >= 1 && month <= 12) {
        var candidate = DateTime(year, month, day);
        // "28.12" typed in January means last December.
        if (yearText == null && candidate.isAfter(today)) {
          year -= 1;
          candidate = DateTime(year, month, day);
        }
        if (candidate.month == month) {
          // "4.5" reads as money; "12.10" or "05.11" (two-digit month) can be
          // a date, and "12.10.2026" always is.
          final twoDigitMonth = dateMatch.group(2)!.length == 2;
          if (yearText != null || twoDigitMonth) {
            dateCandidates.add((index, candidate, yearText != null));
          }
        }
      }
    }
    final amountMatch = _amountPattern.firstMatch(word);
    if (amountMatch != null) {
      var value = double.parse(
          '${amountMatch.group(1)}.${amountMatch.group(2) ?? '0'}');
      if (amountMatch.group(3) != null) value *= 1000;
      if (value > 0 && value <= _maxPhraseAmount) {
        amountCandidates.add((index, value, amountMatch.group(2) != null));
      }
    }
  }

  // 3. "12.10" is a date only when another number can be the amount.
  final dateIndexes = <int>{};
  for (final (index, candidate, explicit) in dateCandidates) {
    final hasOtherAmount = amountCandidates.any((item) => item.$1 != index);
    if (explicit || hasOtherAmount) {
      date ??= candidate;
      dateIndexes.add(index);
      roles[index] = PhraseRole.date;
    }
  }
  final amounts =
      amountCandidates.where((item) => !dateIndexes.contains(item.$1)).toList();
  double? amount;
  if (amounts.isNotEmpty) {
    // Prefer a number with kopecks, otherwise the last number:
    // "2 кофе 9" → 9, and "4 5" is never read as 4.5.
    final chosen =
        amounts.lastWhere((item) => item.$3, orElse: () => amounts.last);
    amount = chosen.$2;
    roles[chosen.$1] = PhraseRole.amount;
  }

  // 4. A single word that starts an account name: "карта", "нал".
  if (account == null) {
    for (var index = 0; index < tokens.length; index++) {
      if (roles[index] != PhraseRole.word) continue;
      final word = values[index];
      if (word.length < 3 ||
          !RegExp(r'^\p{L}+$', unicode: true).hasMatch(word)) {
        continue;
      }
      final matches = accounts.where((item) => item.name
          .toLowerCase()
          .replaceAll('ё', 'е')
          .split(RegExp(r'\s+'))
          .any((part) => part.length >= 3 && part.startsWith(word)));
      if (matches.length == 1) {
        account = matches.single.name;
        roles[index] = PhraseRole.account;
        break;
      }
    }
  }

  // 5. Category from the remaining words.
  String? category;
  final words = [
    for (var index = 0; index < tokens.length; index++)
      if (roles[index] == PhraseRole.word) values[index],
  ];
  if (categories.isNotEmpty && words.isNotEmpty) {
    final model = _categoryWordModel(categories, history);
    final scores = <String, double>{};
    for (final word in words) {
      if (word.length < 2) continue;
      final counts = model[_stem(word)];
      if (counts == null) continue;
      counts.forEach((name, value) {
        scores[name] = (scores[name] ?? 0) + value;
      });
    }
    if (scores.isNotEmpty) {
      final total = scores.values.fold<double>(0, (sum, value) => sum + value);
      final best = scores.entries
          .reduce((left, right) => right.value > left.value ? right : left);
      if (best.value >= 2 && best.value / total >= .6) category = best.key;
    }
  }

  return ParsedPhrase(
    amount: amount,
    date: date,
    account: account,
    category: category,
    tokens: tokens,
    roles: roles,
  );
}

/// What each word of a phrase was recognised as.
enum PhraseRole { word, amount, date, account, currency, joined }

/// "12.10.2026" carries a year, so it can only be a date.
bool yearPresent(String token) =>
    RegExp(r'^\d{1,2}\.\d{1,2}\.(\d{2}|\d{4})$').hasMatch(token.trim());
