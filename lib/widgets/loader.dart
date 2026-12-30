import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../app_state.dart';

/// Carga datos de la API y los vuelve a pedir cuando cambian los datos o [deps].
/// Mientras recarga deja visible lo anterior.
class Loader<T> extends StatefulWidget {
  const Loader({super.key, required this.load, required this.builder, this.deps});

  final Future<T> Function(ApiClient api) load;
  final Widget Function(BuildContext context, T data) builder;
  final Object? deps;

  @override
  State<Loader<T>> createState() => _LoaderState<T>();
}

class _LoaderState<T> extends State<Loader<T>> {
  int? _revision;
  int _request = 0;
  bool _loading = true;
  T? _data;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final revision = AppScope.of(context).revision;
    if (revision != _revision) {
      _revision = revision;
      _load();
    }
  }

  @override
  void didUpdateWidget(Loader<T> old) {
    super.didUpdateWidget(old);
    if (old.deps != widget.deps) _load();
  }

  Future<void> _load() async {
    final request = ++_request;
    final api = AppScope.read(context).api;
    setState(() {
      _loading = true;
      _error = null;
    });
    T? data;
    String? error;
    try {
      data = await widget.load(api);
    } on ApiException catch (e) {
      error = e.message;
    }
    // Se descarta si ya hay una petición más reciente.
    if (!mounted || request != _request) return;
    setState(() {
      _loading = false;
      _error = error;
      if (error == null) _data = data;
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_error != null) return ErrorNotice(message: _error!, onRetry: _load);
    final data = _data;
    if (data == null) {
      return const Center(
        child: Padding(padding: EdgeInsets.all(48), child: CircularProgressIndicator()),
      );
    }
    return Stack(
      children: [
        widget.builder(context, data),
        if (_loading) const Positioned(top: 0, left: 0, right: 0, child: LinearProgressIndicator(minHeight: 2)),
      ],
    );
  }
}

class ErrorNotice extends StatelessWidget {
  const ErrorNotice({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Notice(message: message, action: 'Reintentar', onAction: onRetry);
}

/// Mensaje centrado con una acción: para errores y pantallas sin datos.
class Notice extends StatelessWidget {
  const Notice({super.key, required this.message, this.title, this.action, this.onAction});

  final String? title;
  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 420),
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (title != null) ...[
              Text(title!, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
              const SizedBox(height: 8),
            ],
            Text(message, textAlign: TextAlign.center),
            if (action != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      ),
    ),
  );
}

/// Contenido desplazable, centrado y con ancho máximo.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final side = box.maxWidth > 920 ? (box.maxWidth - 880) / 2 : 20.0;
      // El espacio inferior evita que el botón flotante tape la última fila.
      return ListView(padding: EdgeInsets.fromLTRB(side, 12, side, 96), children: children);
    },
  );
}
