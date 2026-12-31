typedef Json = Map<String, dynamic>;

class Currency {
  const Currency(this.code, this.name, this.decimalPlaces);
  Currency.fromJson(Json j) : this(j['code'], j['name'], j['decimalPlaces']);

  final String code;
  final String name;
  final int decimalPlaces;
}

class PaymentFrecuency {
  PaymentFrecuency.fromJson(Json j)
    : id = j['id'],
      name = j['name'],
      intervalUnit = j['intervalUnit'],
      intervalCount = j['intervalCount'];

  final int id;
  final String name;
  final String intervalUnit;
  final int intervalCount;

  /// Vencimiento que sigue a [from], con las mismas reglas que la API.
  DateTime next(DateTime from) => switch (intervalUnit) {
    'day' => DateTime(from.year, from.month, from.day + intervalCount),
    'week' => DateTime(from.year, from.month, from.day + 7 * intervalCount),
    'month' => _addMonths(from, intervalCount),
    'year' => _addMonths(from, 12 * intervalCount),
    _ => throw StateError('Unidad de intervalo desconocida: $intervalUnit'),
  };

  /// Si el mes de destino es más corto, usa su último día.
  static DateTime _addMonths(DateTime from, int months) {
    final lastDay = DateTime(from.year, from.month + months + 1, 0).day;
    return DateTime(from.year, from.month + months, from.day < lastDay ? from.day : lastDay);
  }
}

/// Ids fijos definidos en database/seed.sql.
abstract final class TransactionTypes {
  static const income = 1;
  static const expense = 2;
}

class User {
  User.fromJson(Json j) : name = j['name'], email = j['email'];

  final String name;
  final String email;
}

class Transaction {
  Transaction.fromJson(Json j)
    : id = j['id'],
      amount = j['amount'],
      typeId = j['transactionTypeId'],
      date = DateTime.parse(j['date']),
      currencyCode = j['currencyCode'],
      pocketId = j['pocketId'],
      recurrentPaymentId = j['recurrentPaymentId'],
      description = j['description'],
      externalId = j['externalId'],
      createdAt = DateTime.parse(j['createdAt']);

  final String id;
  final int amount;
  final int typeId;
  final DateTime date;
  final String currencyCode;
  final String? pocketId;
  final String? recurrentPaymentId;
  final String? description;
  final String? externalId;
  final DateTime createdAt;

  bool get isIncome => typeId == TransactionTypes.income;
  int get signedAmount => isIncome ? amount : -amount;
}

class Pocket {
  Pocket.fromJson(Json j)
    : id = j['id'],
      name = j['name'],
      currencyCode = j['currencyCode'],
      targetAmount = j['targetAmount'],
      isActive = j['isActive'],
      balance = j['balance'],
      createdAt = DateTime.parse(j['createdAt']);

  final String id;
  final String name;
  final String currencyCode;
  final int? targetAmount;
  final bool isActive;
  final int balance;
  final DateTime createdAt;
}

class PocketMovement {
  PocketMovement.fromJson(Json j)
    : id = j['id'],
      amount = j['amount'],
      date = DateTime.parse(j['date']),
      description = j['description'],
      createdAt = DateTime.parse(j['createdAt']);

  final String id;
  final int amount;
  final DateTime date;
  final String? description;
  final DateTime createdAt;
}

class RecurrentPayment {
  RecurrentPayment.fromJson(Json j)
    : id = j['id'],
      name = j['name'],
      amount = j['amount'],
      frecuencyId = j['paymentFrecuencyId'],
      currencyCode = j['currencyCode'],
      nextPaymentDate = DateTime.parse(j['nextPaymentDate']);

  final String id;
  final String name;
  final int amount;
  final int frecuencyId;
  final String currencyCode;
  final DateTime nextPaymentDate;
}

class Budget {
  Budget.fromJson(Json j) : id = j['id'], amount = j['amount'], currencyCode = j['currencyCode'];

  final String id;
  final int amount;
  final String currencyCode;
}

class CurrencySummary {
  CurrencySummary.fromJson(Json j)
    : currencyCode = j['currencyCode'],
      monthIncome = j['monthIncome'],
      monthExpense = j['monthExpense'],
      budget = j['budget'],
      balance = j['balance'],
      available = j['available'];

  final String currencyCode;
  final int monthIncome;
  final int monthExpense;
  final int? budget;
  final int balance;
  final int available;
}

class Paged<T> {
  Paged.fromJson(Json j, T Function(Json) item)
    : items = [for (final e in j['items'] as List) item(e as Json)],
      total = j['total'];

  final List<T> items;
  final int total;
}
