import 'package:intl/intl.dart';

import 'api/models.dart';

/// Límite de la API: los montos son INTEGER en PostgreSQL.
const maxAmount = 2147483647;

String _symbol(String code) => switch (code) {
  'COP' => r'$',
  'USD' => r'US$',
  _ => code,
};

/// Da formato a un monto expresado en la unidad mínima (1050 en USD es US$ 10,50).
String formatMoney(int amount, Currency currency, {bool signed = false}) {
  final digits = amount.abs().toString().padLeft(currency.decimalPlaces + 1, '0');
  final cut = digits.length - currency.decimalPlaces;
  final whole = NumberFormat.decimalPattern('es_CO').format(int.parse(digits.substring(0, cut)));
  final decimals = currency.decimalPlaces == 0 ? '' : ',${digits.substring(cut)}';
  final sign = amount < 0 ? '−' : (signed && amount > 0 ? '+' : '');
  return '$sign${_symbol(currency.code)} $whole$decimals';
}

/// Texto editable de un monto, sin símbolo ni separador de miles.
String editableAmount(int amount, Currency currency) {
  if (currency.decimalPlaces == 0) return '$amount';
  final digits = amount.toString().padLeft(currency.decimalPlaces + 1, '0');
  final cut = digits.length - currency.decimalPlaces;
  return '${digits.substring(0, cut)},${digits.substring(cut)}';
}

/// Convierte lo escrito a la unidad mínima, sin pasar por decimales binarios.
/// Acepta 1.234.567 y 10,50. También 10.50 si la moneda tiene decimales.
/// Devuelve null si es ambiguo, inválido, cero o demasiado grande.
int? parseAmount(String text, Currency currency) {
  var value = text.replaceAll(RegExp(r'\s'), '');
  final places = currency.decimalPlaces;
  if (RegExp(r'^\d{1,3}(\.\d{3})+(,\d+)?$').hasMatch(value)) {
    value = value.replaceAll('.', '');
  } else if (!value.contains(',')) {
    value = value.replaceFirst('.', ',');
  }
  final match = RegExp(r'^(\d{1,12})(?:,(\d+))?$').firstMatch(value);
  if (match == null) return null;
  final decimals = match[2] ?? '';
  if (decimals.length > places) return null;
  final amount = int.parse(match[1]! + decimals.padRight(places, '0'));
  return amount > 0 && amount <= maxAmount ? amount : null;
}
