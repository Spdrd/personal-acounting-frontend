import 'package:flutter_test/flutter_test.dart';
import 'package:personal_acounting/api/models.dart';
import 'package:personal_acounting/projection.dart';

void main() {
  PaymentFrecuency frecuency(int id, String unit, int count) =>
      PaymentFrecuency.fromJson({'id': id, 'name': unit, 'intervalUnit': unit, 'intervalCount': count});
  final frecuencies = [frecuency(1, 'week', 1), frecuency(3, 'month', 1), frecuency(5, 'year', 1)];

  RecurrentPayment payment(int amount, int frecuencyId, String next) => RecurrentPayment.fromJson({
    'id': '$amount',
    'name': 'Pago',
    'amount': amount,
    'paymentFrecuencyId': frecuencyId,
    'currencyCode': 'COP',
    'nextPaymentDate': next,
  });

  CurrencySummary summary({int income = 0, int expense = 0, int? budget, int balance = 0}) => CurrencySummary.fromJson({
    'currencyCode': 'COP',
    'monthIncome': income,
    'monthExpense': expense,
    'budget': budget,
    'balance': balance,
    'available': balance,
  });

  List<MonthProjection> run({
    CurrencySummary? current,
    CurrencySummary? next,
    List<RecurrentPayment> payments = const [],
  }) => project(month: DateTime(2026, 12), current: current, next: next, payments: payments, frecuencies: frecuencies);

  test('avanza las fechas como la API', () {
    expect(frecuencies[0].next(DateTime(2026, 12, 28)), DateTime(2027, 1, 4));
    expect(frecuencies[1].next(DateTime(2027, 1, 31)), DateTime(2027, 2, 28));
    expect(frecuencies[1].next(DateTime(2026, 12, 15)), DateTime(2027, 1, 15));
    expect(frecuencies[2].next(DateTime(2028, 2, 29)), DateTime(2029, 2, 28));
  });

  test('reparte los pagos fijos entre los dos meses, cruzando el año', () {
    final [december, january] = run(
      current: summary(expense: 200, balance: 1000),
      next: summary(balance: 1000),
      payments: [payment(100, 3, '2026-12-31'), payment(10, 1, '2026-12-28'), payment(500, 3, '2027-02-01')],
    );
    expect((december.spent, december.fixed, december.fixedCount, december.expense), (200, 110, 2, 310));
    // Los 200 ya gastados no se descuentan otra vez del saldo.
    expect(december.finalBalance, 890);
    expect((january.month, january.fixed, january.fixedCount), (DateTime(2027, 1), 140, 5));
    expect(january.finalBalance, 750);
  });

  test('los pagos vencidos cuentan en el mes actual', () {
    final [december, january] = run(payments: [payment(100, 3, '2026-11-20')]);
    expect((december.fixed, december.fixedCount, december.finalBalance), (200, 2, -200));
    expect((january.fixed, january.finalBalance), (100, -300));
  });

  test('el presupuesto cubre los pagos fijos y no los suma dos veces', () {
    final [december, january] = run(
      current: summary(expense: 300, budget: 500, balance: 1000),
      next: summary(budget: 50, balance: 1000),
      payments: [payment(100, 3, '2026-12-31')],
    );
    expect((december.budgetLeft, december.expense, december.finalBalance), (100, 500, 800));
    // Si los pagos fijos superan el presupuesto, manda lo que hay que pagar.
    expect((january.budgetLeft, january.expense, january.finalBalance), (0, 100, 700));
  });

  test('lo ya registrado para el mes siguiente solo afecta a ese mes', () {
    // Saldo 1000 = 700 hasta hoy + 400 de ingreso − 100 de gasto en enero.
    final [december, january] = run(
      current: summary(balance: 1000),
      next: summary(income: 400, expense: 100, balance: 1000),
    );
    expect(december.finalBalance, 700);
    expect(january.finalBalance, 1000);
  });
}
