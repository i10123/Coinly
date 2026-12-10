import 'package:coinly/src/loan_calculation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('extra payments shorten a zero-interest loan and cap the last payment',
      () {
    final result = calculateLoanRepayment(
      principalCents: 120000,
      annualRate: 0,
      months: 12,
      extraCents: 15000,
    );
    expect(result, (paymentCents: 10000, interestCents: 0, months: 5));
  });

  test('one-time and recurring payments reduce interest at the same base rate',
      () {
    LoanRepayment scenario(int extra, {bool recurring = true}) =>
        calculateLoanRepayment(
          principalCents: 100000,
          annualRate: 12,
          months: 2,
          extraCents: extra,
          recurring: recurring,
        );

    expect(scenario(0), (paymentCents: 50751, interestCents: 1502, months: 2));
    expect(scenario(10000, recurring: false).interestCents, 1402);
    expect(scenario(100000),
        (paymentCents: 50751, interestCents: 1000, months: 1));

    final once = calculateLoanRepayment(
      principalCents: 120000,
      annualRate: 0,
      months: 12,
      extraCents: 15000,
      recurring: false,
    );
    expect(once.months, 11);
  });
}
