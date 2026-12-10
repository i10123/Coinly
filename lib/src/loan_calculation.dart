import 'dart:math' as math;

typedef LoanRepayment = ({int paymentCents, int interestCents, int months});

LoanRepayment calculateLoanRepayment({
  required int principalCents,
  required double annualRate,
  required int months,
  int extraCents = 0,
  bool recurring = true,
}) {
  assert(principalCents > 0 && months > 0 && extraCents >= 0);
  assert(annualRate.isFinite && annualRate >= 0);

  final monthlyRate = annualRate / 1200;
  final payment = monthlyRate == 0
      ? principalCents / months
      : principalCents * monthlyRate / (1 - math.pow(1 + monthlyRate, -months));
  final paymentCents = math.max(1, payment.round());
  var balance = principalCents;
  var interestCents = 0;
  var elapsed = 0;
  while (balance > 0) {
    final interest = (balance * monthlyRate).round();
    interestCents += interest;
    balance += interest;
    elapsed++;

    // Close the original schedule on time if rounding leaves a few cents.
    final regularPayment =
        elapsed == months ? balance : math.min(balance, paymentCents);
    final extraPayment = recurring || elapsed == 1 ? extraCents : 0;
    balance -= regularPayment;
    balance -= math.min(balance, extraPayment);
  }
  return (
    paymentCents: paymentCents,
    interestCents: interestCents,
    months: elapsed,
  );
}
