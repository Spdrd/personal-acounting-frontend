import 'package:flutter_test/flutter_test.dart';
import 'package:personal_acounting/api/models.dart';
import 'package:personal_acounting/money.dart';

void main() {
  const cop = Currency('COP', 'Peso', 0);
  const usd = Currency('USD', 'Dólar', 2);

  test('da formato en la unidad mínima', () {
    expect(formatMoney(1234567, cop), r'$ 1.234.567');
    expect(formatMoney(1050, usd), r'US$ 10,50');
    expect(formatMoney(5, usd), r'US$ 0,05');
    expect(formatMoney(-1050, usd), r'−US$ 10,50');
    expect(formatMoney(7, cop, signed: true), r'+$ 7');
  });

  test('interpreta lo que se escribe', () {
    expect(parseAmount('1.234.567', cop), 1234567);
    expect(parseAmount('50000', cop), 50000);
    expect(parseAmount('10,5', usd), 1050);
    expect(parseAmount('10.50', usd), 1050);
    expect(parseAmount('1.234,56', usd), 123456);
    expect(parseAmount('19,99', usd), 1999);
  });

  test('rechaza montos inválidos o ambiguos', () {
    for (final text in ['', '0', '10,5', '10.50', '1.23.456', ',', '2147483648']) {
      expect(parseAmount(text, cop), isNull, reason: text);
    }
    for (final text in ['0,00', '10,555', '1,2,3', '99999999999']) {
      expect(parseAmount(text, usd), isNull, reason: text);
    }
  });

  test('un monto editable se vuelve a leer igual', () {
    for (final amount in [1, 5, 1050, 123456, maxAmount]) {
      expect(parseAmount(editableAmount(amount, usd), usd), amount);
      expect(parseAmount(editableAmount(amount, cop), cop), amount);
    }
  });
}
