import 'dart:math';

import 'api/models.dart';

/// Lo que se espera gastar en un mes y el dinero total con el que terminaría.
class MonthProjection {
  const MonthProjection({
    required this.month,
    required this.income,
    required this.spent,
    required this.fixed,
    required this.fixedCount,
    required this.budgetLeft,
    required this.hasBudget,
    required this.finalBalance,
  });

  final DateTime month;

  /// Ingresos ya registrados con fecha de este mes.
  final int income;

  /// Gastos ya registrados con fecha de este mes.
  final int spent;

  /// Pagos fijos que faltan por registrar.
  final int fixed;
  final int fixedCount;

  /// Parte del presupuesto que aún no cubren los gastos ni los pagos fijos.
  final int budgetLeft;
  final bool hasBudget;
  final int finalBalance;

  int get expense => spent + fixed + budgetLeft;
}

/// Proyecta una moneda en el mes de [current] y el siguiente.
///
/// [current] y [next] son los resúmenes de esos meses, o null si no hay datos en esa moneda.
/// No supone ingresos futuros: solo cuenta los registrados.
List<MonthProjection> project({
  required DateTime month,
  required CurrencySummary? current,
  required CurrencySummary? next,
  required Iterable<RecurrentPayment> payments,
  required List<PaymentFrecuency> frecuencies,
}) {
  final nextMonth = DateTime(month.year, month.month + 1);
  final end = DateTime(month.year, month.month + 2);
  final fixed = [0, 0];
  final counts = [0, 0];
  for (final payment in payments) {
    final frecuency = frecuencies.where((f) => f.id == payment.frecuencyId).firstOrNull;
    DateTime? date = payment.nextPaymentDate;
    while (date != null && date.isBefore(end)) {
      // Los vencidos sin pagar cuentan en el mes actual.
      final i = date.isBefore(nextMonth) ? 0 : 1;
      fixed[i] += payment.amount;
      counts[i]++;
      date = frecuency?.next(date);
    }
  }

  MonthProjection build(int i, DateTime date, CurrencySummary? summary, int Function(int pending) finalBalance) {
    final spent = summary?.monthExpense ?? 0;
    final budget = summary?.budget;
    final budgetLeft = max(0, (budget ?? 0) - spent - fixed[i]);
    return MonthProjection(
      month: date,
      income: summary?.monthIncome ?? 0,
      spent: spent,
      fixed: fixed[i],
      fixedCount: counts[i],
      budgetLeft: budgetLeft,
      hasBudget: budget != null,
      finalBalance: finalBalance(fixed[i] + budgetLeft),
    );
  }

  final nextNet = (next?.monthIncome ?? 0) - (next?.monthExpense ?? 0);
  final balance = current?.balance ?? next?.balance ?? 0;
  // El saldo de la API no tiene límite de fecha: ya incluye lo registrado para el mes siguiente.
  final first = build(0, month, current, (pending) => balance - nextNet - pending);
  final second = build(1, nextMonth, next, (pending) => first.finalBalance + nextNet - pending);
  return [first, second];
}
