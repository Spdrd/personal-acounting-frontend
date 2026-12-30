import 'package:flutter/widgets.dart';

import 'api/api_client.dart';
import 'api/models.dart';

enum SessionStatus { loading, signedOut, signedIn, unreachable }

/// Sesión, catálogos y aviso de cambios en los datos.
class AppState extends ChangeNotifier {
  AppState(this.api) {
    api.onSessionExpired = () {
      notice = 'Tu sesión caducó. Inicia sesión de nuevo.';
      _setStatus(SessionStatus.signedOut);
    };
  }

  final ApiClient api;
  SessionStatus status = SessionStatus.loading;
  String? notice;
  late User user;
  late List<Currency> currencies;
  late List<PaymentFrecuency> frecuencies;

  /// Cambia con cada dato guardado, para que las pantallas se recarguen.
  int revision = 0;

  /// Última moneda usada, para proponerla en el siguiente formulario.
  late String preferredCurrency;

  Currency currency(String code) => currencies.firstWhere((c) => c.code == code, orElse: () => Currency(code, code, 0));

  Future<void> restore() => _enter(api.restoreSession);

  Future<void> login(String email, String password) async {
    await api.login(email, password);
    await _enter(() async => true);
  }

  Future<void> register(String name, String email, String password) async {
    await api.register(name, email, password);
    await _enter(() async => true);
  }

  Future<void> logout() async {
    notice = null;
    _setStatus(SessionStatus.signedOut);
    await api.logout();
  }

  void dataChanged() {
    revision++;
    notifyListeners();
  }

  Future<void> _enter(Future<bool> Function() open) async {
    _setStatus(SessionStatus.loading);
    try {
      if (!await open()) return _setStatus(SessionStatus.signedOut);
      final [me, currencyList, frecuencyList] = await Future.wait([
        api.get('/auth/me'),
        api.get('/catalogs/currencies'),
        api.get('/catalogs/payment-frecuencies'),
      ]);
      user = User.fromJson(me);
      currencies = [for (final j in currencyList) Currency.fromJson(j)];
      frecuencies = [for (final j in frecuencyList) PaymentFrecuency.fromJson(j)];
      preferredCurrency = currencies.first.code;
      notice = null;
      _setStatus(SessionStatus.signedIn);
    } on ApiException catch (e) {
      if (status == SessionStatus.signedOut) return;
      notice = e.message;
      _setStatus(SessionStatus.unreachable);
    }
  }

  void _setStatus(SessionStatus value) {
    status = value;
    notifyListeners();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child}) : super(notifier: state);

  static AppState of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Para usar en acciones, sin suscribirse a los cambios.
  static AppState read(BuildContext context) => context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}
