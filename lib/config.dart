/// Valores fijados al compilar con `--dart-define-from-file=config/local.json`.
abstract final class Config {
  static const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:5080');

  /// Identifica a la app ante la API. No es un secreto: se puede extraer del programa compilado.
  static const apiKey = String.fromEnvironment('API_KEY');
}
