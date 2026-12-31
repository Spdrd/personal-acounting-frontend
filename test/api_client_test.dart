import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:personal_acounting/api/api_client.dart';
import 'package:personal_acounting/api/token_store.dart';

class MemoryStore implements TokenStore {
  MemoryStore([this.token]);
  String? token;

  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String value) async => token = value;
  @override
  Future<void> clear() async => token = null;
}

http.Response json(Object body, [int status = 200]) => http.Response.bytes(utf8.encode(jsonEncode(body)), status);

void main() {
  late MemoryStore store;
  late int refreshes;
  late bool expired;

  ApiClient build(Future<http.Response> Function(http.Request) handler) {
    refreshes = 0;
    expired = false;
    return ApiClient(baseUrl: 'http://api', apiKey: 'clave', tokens: store, client: MockClient(handler))
      ..onSessionExpired = () => expired = true;
  }

  /// Acepta solo el último token de acceso y consume cada refresh token una vez, como la API.
  Future<http.Response> server(http.Request r) async {
    if (r.url.path.endsWith('/auth/refresh')) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
      if (jsonDecode(r.body)['refreshToken'] != 'r$refreshes') return json({'detail': 'no'}, 401);
      refreshes++;
      return json({'accessToken': 'a$refreshes', 'refreshToken': 'r$refreshes'});
    }
    return r.headers['Authorization'] == 'Bearer a$refreshes' && refreshes > 0
        ? json({'key': r.headers['X-Api-Key']})
        : http.Response('', 401);
  }

  test('peticiones simultáneas renuevan la sesión una sola vez', () async {
    store = MemoryStore('r0');
    final api = build(server);
    final results = await Future.wait([for (var i = 0; i < 5; i++) api.get('/x')]);
    expect(results, everyElement({'key': 'clave'}));
    expect(refreshes, 1);
    expect(store.token, 'r1');
    expect(expired, isFalse);
  });

  test('un refresh rechazado termina la sesión', () async {
    store = MemoryStore('viejo');
    final api = build(server);
    await expectLater(api.get('/x'), throwsA(isA<ApiException>()));
    expect(expired, isTrue);
    expect(store.token, isNull);
  });

  test('al abrir la app avisa si la sesión guardada ya no es válida', () async {
    store = MemoryStore('viejo');
    expect(await build(server).restoreSession(), isFalse);
    expect(expired, isTrue);

    store = MemoryStore();
    expect(await build(server).restoreSession(), isFalse);
    expect(expired, isFalse, reason: 'sin sesión guardada no hay nada que avisar');
  });

  test('sin conexión se conserva la sesión', () async {
    store = MemoryStore('r0');
    final api = build((_) async => throw http.ClientException('sin red'));
    await expectLater(api.restoreSession(), throwsA(isA<ApiException>()));
    expect(expired, isFalse);
    expect(store.token, 'r0');
  });

  test('una API key inválida no cierra la sesión', () async {
    store = MemoryStore('r0');
    final api = build((_) async => json({'detail': 'API key ausente o inválida.'}, 401));
    await expectLater(api.get('/x'), throwsA(isA<ApiException>()));
    expect(expired, isFalse);
    expect(store.token, 'r0');
  });

  test('muestra el detalle de los errores de validación', () async {
    store = MemoryStore();
    final api = build(
      (_) async => http.Response(
        jsonEncode({
          'errors': {
            'pocketId': ['El bolsillo está inactivo.'],
          },
        }),
        400,
        headers: {'content-type': 'application/json; charset=utf-8'},
      ),
    );
    await expectLater(
      api.login('a', 'b'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', 'El bolsillo está inactivo.')),
    );
  });
}
