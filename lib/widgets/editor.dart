import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_state.dart';
import '../dates.dart';
import '../money.dart';

/// Abre un formulario: panel inferior en pantallas angostas, diálogo en las anchas.
Future<void> showEditor(BuildContext context, Widget editor) {
  if (MediaQuery.sizeOf(context).width >= 700) {
    return showDialog(
      context: context,
      builder: (_) => Dialog(
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 460), child: editor),
      ),
    );
  }
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: editor,
    ),
  );
}

/// Formulario con guardado, borrado con confirmación y errores.
class Editor extends StatefulWidget {
  const Editor({
    super.key,
    required this.title,
    required this.saveLabel,
    required this.savedMessage,
    required this.onSave,
    required this.children,
    this.onDelete,
    this.deleteLabel = 'Eliminar',
    this.deleteQuestion,
  });

  final String title;
  final String saveLabel;
  final String savedMessage;
  final Future<void> Function(ApiClient api) onSave;
  final Future<void> Function(ApiClient api)? onDelete;
  final String deleteLabel;
  final String? deleteQuestion;
  final List<Widget> children;

  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final _form = GlobalKey<FormState>();
  bool _busy = false;
  String? _error;

  Future<void> _run(Future<void> Function(ApiClient api) action, String message) async {
    final state = AppScope.read(context);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action(state.api);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
      return;
    }
    if (mounted) navigator.pop();
    state.dataChanged();
    messenger.showSnackBar(SnackBar(content: Text(message)));
  }

  void _save() {
    if (!_busy && _form.currentState!.validate()) _run(widget.onSave, widget.savedMessage);
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(widget.deleteQuestion ?? '¿Eliminar?'),
        content: const Text('Esta acción no se puede deshacer.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: Text(widget.deleteLabel)),
        ],
      ),
    );
    if (confirmed == true && mounted) await _run(widget.onDelete!, 'Eliminado');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title, style: theme.textTheme.titleLarge),
            for (final child in widget.children) Padding(padding: const EdgeInsets.only(top: 16), child: child),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Semantics(
                  liveRegion: true,
                  child: Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
                ),
              ),
            const SizedBox(height: 24),
            Row(
              children: [
                if (widget.onDelete != null)
                  TextButton(
                    onPressed: _busy ? null : _delete,
                    style: TextButton.styleFrom(foregroundColor: theme.colorScheme.error),
                    child: Text(widget.deleteLabel),
                  ),
                const Spacer(),
                TextButton(onPressed: _busy ? null : () => Navigator.pop(context), child: const Text('Cancelar')),
                const SizedBox(width: 8),
                FilledButton(onPressed: _busy ? null : _save, child: Text(widget.saveLabel)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class AmountField extends StatelessWidget {
  const AmountField({
    super.key,
    required this.controller,
    required this.currency,
    this.label = 'Monto',
    this.optional = false,
    this.autofocus = false,
  });

  final TextEditingController controller;
  final Currency currency;
  final String label;
  final bool optional;
  final bool autofocus;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    autofocus: autofocus,
    keyboardType: const TextInputType.numberWithOptions(decimal: true),
    inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]'))],
    style: Theme.of(context).textTheme.titleLarge,
    decoration: InputDecoration(labelText: label, suffixText: currency.code),
    validator: (value) {
      if (optional && value!.trim().isEmpty) return null;
      if (parseAmount(value!, currency) != null) return null;
      return currency.decimalPlaces == 0
          ? 'Escribe un monto mayor que cero, sin decimales'
          : 'Escribe un monto válido, por ejemplo 10,50';
    },
  );
}

class NameField extends StatelessWidget {
  const NameField({super.key, required this.controller, this.hint});

  final TextEditingController controller;
  final String? hint;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    maxLength: 100,
    textCapitalization: TextCapitalization.sentences,
    decoration: InputDecoration(labelText: 'Nombre', hintText: hint, counterText: ''),
    validator: (value) => value!.trim().isEmpty ? 'Escribe un nombre' : null,
  );
}

class DescriptionField extends StatelessWidget {
  const DescriptionField({super.key, required this.controller});

  final TextEditingController controller;

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    maxLength: 255,
    textCapitalization: TextCapitalization.sentences,
    decoration: const InputDecoration(labelText: 'Descripción (opcional)', counterText: ''),
  );
}

/// Texto opcional para la API: vacío equivale a no enviarlo.
String? optionalText(TextEditingController controller) {
  final text = controller.text.trim();
  return text.isEmpty ? null : text;
}

class CurrencyField extends StatelessWidget {
  const CurrencyField({super.key, required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String>(
    initialValue: value,
    isExpanded: true,
    decoration: const InputDecoration(labelText: 'Moneda'),
    items: [
      for (final c in AppScope.read(context).currencies)
        DropdownMenuItem(
          value: c.code,
          child: Text(c.name, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: (code) => onChanged(code!),
  );
}

class DateField extends StatelessWidget {
  const DateField({super.key, required this.value, required this.onChanged, this.label = 'Fecha'});

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(4),
    onTap: () async {
      final picked = await showDatePicker(
        context: context,
        initialDate: value,
        firstDate: DateTime(2000),
        lastDate: DateTime(2100),
      );
      if (picked != null) onChanged(picked);
    },
    child: InputDecorator(
      decoration: InputDecoration(labelText: label, suffixIcon: const Icon(Icons.calendar_today_outlined, size: 20)),
      child: Text(shortDate(value)),
    ),
  );
}

/// Bolsillos de una moneda, más «Ninguno».
class PocketField extends StatelessWidget {
  const PocketField({super.key, required this.pockets, required this.value, required this.onChanged});

  final List<Pocket> pockets;
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) => DropdownButtonFormField<String?>(
    // La clave reinicia el campo cuando cambia la lista (otra moneda).
    key: ValueKey(pockets.map((p) => p.id).join()),
    initialValue: pockets.any((p) => p.id == value) ? value : null,
    isExpanded: true,
    decoration: const InputDecoration(labelText: 'Bolsillo'),
    items: [
      const DropdownMenuItem(value: null, child: Text('Ninguno')),
      for (final p in pockets)
        DropdownMenuItem(
          value: p.id,
          child: Text(p.name, overflow: TextOverflow.ellipsis),
        ),
    ],
    onChanged: onChanged,
  );
}
