import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'token_store.dart';

class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;

  /// Null si no hubo respuesta del servidor.
  final int? statusCode;

  @override
  String toString() => message;
}

/// Habla con la API: añade la clave de la app, el token del usuario y renueva la sesión.
class ApiClient {
  ApiClient({required this.baseUrl, required this.apiKey, required this.tokens, http.Client? client})
    : _http = client ?? http.Client();

  final String baseUrl;
  final String apiKey;
  final TokenStore tokens;
  final http.Client _http;

  /// Se llama cuando la sesión deja de ser válida.
  void Function()? onSessionExpired;

  String? _accessToken; // Solo en memoria.
  Future<bool>? _refreshing;

  Future<dynamic> get(String path, [Map<String, String> query = const {}]) => _authorized('GET', path, query: query);
  Future<dynamic> post(String path, Object body) => _authorized('POST', path, body: body);
  Future<dynamic> put(String path, Object body) => _authorized('PUT', path, body: body);
  Future<dynamic> delete(String path) => _authorized('DELETE', path);

  Future<void> login(String email, String password) async =>
      _startSession(await _send('POST', '/auth/login', body: {'email': email, 'password': password}));

  Future<void> register(String name, String email, String password) async =>
      _startSession(await _send('POST', '/auth/register', body: {'name': name, 'email': email, 'password': password}));

  /// Recupera la sesión guardada. Devuelve false si no hay o ya no es válida.
  Future<bool> restoreSession() => _refresh();

  Future<void> logout() async {
    final refreshToken = await tokens.read();
    _accessToken = null;
    await tokens.clear();
    if (refreshToken == null) return;
    try {
      await _send('POST', '/auth/logout', body: {'refreshToken': refreshToken});
    } on ApiException {
      // Sin conexión: la sesión ya se borró del dispositivo y el token caduca solo.
    }
  }

  Future<dynamic> _authorized(String method, String path, {Map<String, String> query = const {}, Object? body}) async {
    final used = _accessToken;
    try {
      return await _send(method, path, query: query, body: body, token: used);
    } on ApiException catch (e) {
      if (e.statusCode != 401) rethrow;
    }
    // Otra petición pudo renovar el token mientras esta esperaba.
    if (_accessToken == null || _accessToken == used) {
      if (!await _refresh()) {
        onSessionExpired?.call(); // También cubre que no hubiera token guardado.
        throw const ApiException('Tu sesión caducó. Inicia sesión de nuevo.', statusCode: 401);
      }
    }
    return _send(method, path, query: query, body: body, token: _accessToken);
  }

  /// Un solo refresh a la vez: la API cierra la sesión si un token se usa dos veces.
  Future<bool> _refresh() => _refreshing ??= _doRefresh().whenComplete(() => _refreshing = null);

  Future<bool> _doRefresh() async {
    // Se lee siempre del almacén: en web, otra pestaña pudo haberlo renovado.
    final refreshToken = await tokens.read();
    if (refreshToken == null) return false;
    try {
      await _startSession(await _send('POST', '/auth/refresh', body: {'refreshToken': refreshToken}));
      return true;
    } on ApiException catch (e) {
      // Solo un rechazo del servidor termina la sesión; un fallo de red, no.
      if (e.statusCode != 401) rethrow;
      _accessToken = null;
      await tokens.clear();
      onSessionExpired?.call();
      return false;
    }
  }

  Future<void> _startSession(dynamic response) async {
    await tokens.write(response['refreshToken'] as String);
    _accessToken = response['accessToken'] as String;
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Map<String, String> query = const {},
    Object? body,
    String? token,
  }) async {
    final uri = Uri.parse('$baseUrl/api/v1$path').replace(queryParameters: query.isEmpty ? null : query);
    final request = http.Request(method, uri)..headers['X-Api-Key'] = apiKey;
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    if (body != null) {
      request.headers['Content-Type'] = 'application/json';
      request.body = jsonEncode(body);
    }

    final http.Response response;
    try {
      response = await _http.send(request).then(http.Response.fromStream).timeout(const Duration(seconds: 15));
    } on TimeoutException {
      throw const ApiException('El servidor tardó demasiado en responder. Inténtalo de nuevo.');
    } on Exception {
      throw const ApiException('No hay conexión con el servidor. Revisa tu red e inténtalo de nuevo.');
    }

    dynamic data;
    try {
      data = response.bodyBytes.isEmpty ? null : jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      data = null;
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return data;
    throw _error(response.statusCode, data);
  }

  static ApiException _error(int status, dynamic data) {
    if (data is Map) {
      final detail = data['detail'];
      if (status == 401 && detail is String && detail.startsWith('API key')) {
        // Sin código 401: no es un problema de la sesión, y no debe cerrarla.
        return const ApiException('Esta versión de la app no está autorizada. Revisa su API_KEY.');
      }
      final errors = data['errors'];
      if (errors is Map && errors.isNotEmpty) {
        return ApiException((errors.values.first as List).first.toString(), statusCode: status);
      }
      if (status < 500 && detail is String) return ApiException(detail, statusCode: status);
    }
    return ApiException(switch (status) {
      404 => 'Ese registro ya no existe.',
      429 => 'Hiciste demasiadas peticiones. Espera un minuto e inténtalo de nuevo.',
      >= 500 => 'El servidor tuvo un problema. Inténtalo de nuevo en unos minutos.',
      _ => 'No se pudo completar la acción (código $status).',
    }, statusCode: status);
  }
}
