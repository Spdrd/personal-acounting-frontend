import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'api/api_client.dart';
import 'api/token_store.dart';
import 'app_state.dart';
import 'config.dart';
import 'pages/home_page.dart';
import 'pages/login_page.dart';
import 'theme.dart';
import 'widgets/loader.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('es');
  final api = ApiClient(baseUrl: Config.apiUrl, apiKey: Config.apiKey, tokens: SecureTokenStore());
  runApp(AccountingApp(state: AppState(api)..restore()));
}

class AccountingApp extends StatefulWidget {
  const AccountingApp({super.key, required this.state});

  final AppState state;

  @override
  State<AccountingApp> createState() => _AccountingAppState();
}

class _AccountingAppState extends State<AccountingApp> {
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    widget.state.addListener(_closeRoutesOnSignOut);
  }

  @override
  void dispose() {
    widget.state.removeListener(_closeRoutesOnSignOut);
    super.dispose();
  }

  void _closeRoutesOnSignOut() {
    if (widget.state.status == SessionStatus.signedOut) {
      _navigator.currentState?.popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) => AppScope(
    state: widget.state,
    child: MaterialApp(
      title: 'Contabilidad personal',
      navigatorKey: _navigator,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      locale: const Locale('es', 'CO'),
      supportedLocales: const [Locale('es', 'CO'), Locale('es')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: const _SessionGate(),
    ),
  );
}

class _SessionGate extends StatelessWidget {
  const _SessionGate();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return switch (state.status) {
      SessionStatus.loading => const Scaffold(body: Center(child: CircularProgressIndicator())),
      SessionStatus.signedOut => const LoginPage(),
      SessionStatus.unreachable => Scaffold(
        body: ErrorNotice(message: state.notice!, onRetry: state.restore),
      ),
      SessionStatus.signedIn => const HomePage(),
    };
  }
}
