import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../app_state.dart';
import '../theme.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _registering = false;
  bool _showPassword = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy || !_form.currentState!.validate()) return;
    final state = AppScope.read(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final email = _email.text.trim();
      if (_registering) {
        await state.register(_name.text.trim(), email, _password.text);
      } else {
        await state.login(email, _password.text);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _error = _registering && e.statusCode == 409 ? 'Ya hay una cuenta con ese correo. Inicia sesión.' : e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = _error ?? AppScope.of(context).notice;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: AutofillGroup(
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const _StripMark(),
                      const SizedBox(height: 28),
                      Text(
                        _registering ? 'Crea tu cuenta' : 'Cada peso en su bolsillo',
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: 24),
                      if (_registering) ...[
                        TextFormField(
                          controller: _name,
                          maxLength: 100,
                          autofillHints: const [AutofillHints.name],
                          textInputAction: TextInputAction.next,
                          textCapitalization: TextCapitalization.words,
                          decoration: const InputDecoration(labelText: 'Nombre', counterText: ''),
                          validator: (v) => v!.trim().isEmpty ? 'Escribe tu nombre' : null,
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autofillHints: const [AutofillHints.email],
                        textInputAction: TextInputAction.next,
                        autocorrect: false,
                        decoration: const InputDecoration(labelText: 'Correo'),
                        validator: (v) =>
                            RegExp(r'^[^@\s]+@[^@\s]+$').hasMatch(v!.trim()) ? null : 'Escribe un correo válido',
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _password,
                        obscureText: !_showPassword,
                        autofillHints: [_registering ? AutofillHints.newPassword : AutofillHints.password],
                        textInputAction: TextInputAction.done,
                        onFieldSubmitted: (_) => _submit(),
                        decoration: InputDecoration(
                          labelText: 'Contraseña',
                          helperText: _registering ? 'Mínimo 10 caracteres' : null,
                          suffixIcon: IconButton(
                            tooltip: _showPassword ? 'Ocultar contraseña' : 'Mostrar contraseña',
                            icon: Icon(_showPassword ? Icons.visibility_off_outlined : Icons.visibility_outlined),
                            onPressed: () => setState(() => _showPassword = !_showPassword),
                          ),
                        ),
                        validator: (v) {
                          if (v!.isEmpty) return 'Escribe tu contraseña';
                          return _registering && v.length < 10 ? 'Usa al menos 10 caracteres' : null;
                        },
                      ),
                      if (message != null) ...[
                        const SizedBox(height: 16),
                        Semantics(
                          liveRegion: true,
                          child: Text(message, style: TextStyle(color: theme.colorScheme.error)),
                        ),
                      ],
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _busy ? null : _submit,
                        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                        child: Text(_registering ? 'Crear cuenta' : 'Iniciar sesión'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                _registering = !_registering;
                                _error = null;
                              }),
                        child: Text(_registering ? 'Ya tengo cuenta' : 'Crear una cuenta'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// La franja de dinero cortada en bolsillos, como marca de la app.
class _StripMark extends StatelessWidget {
  const _StripMark();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 72,
        child: Row(
          spacing: 3,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Expanded(flex: 50, child: ColoredBox(color: Notes.violet)),
            for (final (i, flex) in const [22, 14, 9].indexed)
              Expanded(
                flex: flex,
                child: ColoredBox(color: Notes.pockets[i]),
              ),
          ],
        ),
      ),
    ),
  );
}
