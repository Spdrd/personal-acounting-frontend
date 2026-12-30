import 'package:intl/intl.dart';

/// Fecha sin hora, en el formato de la API.
String toApiDate(DateTime date) => DateFormat('yyyy-MM-dd').format(date);

DateTime today() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

String _capitalized(String text) => text[0].toUpperCase() + text.substring(1);

String monthName(DateTime date) => _capitalized(DateFormat("MMMM 'de' y", 'es').format(date));

String shortDate(DateTime date) =>
    DateFormat(date.year == today().year ? "d 'de' MMM" : "d 'de' MMM y", 'es').format(date);

String dayHeading(DateTime date) {
  // En UTC, para que un cambio de hora no altere la cuenta de días.
  final now = today();
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(date.year, date.month, date.day)).inDays;
  if (days == 0) return 'Hoy';
  if (days == 1) return 'Ayer';
  return _capitalized(DateFormat("EEEE d 'de' MMMM", 'es').format(date));
}
