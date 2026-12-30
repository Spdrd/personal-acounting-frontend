import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_state.dart';
import '../dates.dart';
import '../money.dart';
import '../widgets/editor.dart';
import '../widgets/loader.dart';

class RecurrentPage extends StatelessWidget {
  const RecurrentPage({super.key});

  @override
  Widget build(BuildContext context) => Loader(
    load: (api) async => [for (final j in await api.get('/recurrent-payments')) RecurrentPayment.fromJson(j)],
    builder: (context, payments) => payments.isEmpty
        ? Notice(
            title: 'Que no se te pase ninguno',
            message:
                'Guarda lo que pagas cada cierto tiempo, como el arriendo o una suscripción, y verás cuándo vence.',
            action: 'Crear pago fijo',
            onAction: () => showEditor(context, const RecurrentEditor()),
          )
        : PageBody(children: [for (final p in payments) RecurrentTile(payment: p)]),
  );
}

class RecurrentTile extends StatelessWidget {
  const RecurrentTile({super.key, required this.payment});

  final RecurrentPayment payment;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = AppScope.of(context);
    final frecuency = state.frecuencies.where((f) => f.id == payment.frecuencyId).firstOrNull?.name;
    final date = payment.nextPaymentDate;
    final overdue = date.isBefore(today());
    final due = date == today() ? 'Vence hoy' : '${overdue ? 'Venció' : 'Vence'} el ${shortDate(date)}';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(payment.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '${formatMoney(payment.amount, state.currency(payment.currencyCode))}\n',
              style: theme.textTheme.titleMedium!.copyWith(color: theme.colorScheme.onSurface),
            ),
            TextSpan(
              text: due,
              style: overdue ? TextStyle(color: theme.colorScheme.error) : null,
            ),
            if (frecuency != null) TextSpan(text: ', ${frecuency.toLowerCase()}'),
          ],
        ),
      ),
      trailing: FilledButton.tonal(
        onPressed: () => showEditor(context, PayEditor(payment: payment)),
        child: const Text('Registrar pago'),
      ),
      onTap: () => showEditor(context, RecurrentEditor(payment: payment)),
    );
  }
}

class RecurrentEditor extends StatefulWidget {
  const RecurrentEditor({super.key, this.payment});

  final RecurrentPayment? payment;

  @override
  State<RecurrentEditor> createState() => _RecurrentEditorState();
}

class _RecurrentEditorState extends State<RecurrentEditor> {
  late final _state = AppScope.read(context);
  late String _currency = widget.payment?.currencyCode ?? _state.preferredCurrency;
  late int? _frecuencyId = widget.payment?.frecuencyId;
  late DateTime _next = widget.payment?.nextPaymentDate ?? today();
  late final _name = TextEditingController(text: widget.payment?.name);
  late final _amount = TextEditingController(
    text: widget.payment == null ? '' : editableAmount(widget.payment!.amount, _state.currency(_currency)),
  );

  @override
  void dispose() {
    _name.dispose();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _delete(ApiClient api) async {
    try {
      await api.delete('/recurrent-payments/${widget.payment!.id}');
    } on ApiException catch (e) {
      if (e.statusCode != 409) rethrow;
      throw const ApiException('No se puede eliminar porque ya tiene pagos registrados.', statusCode: 409);
    }
  }

  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;
    final currency = _state.currency(_currency);
    return Editor(
      title: payment == null ? 'Nuevo pago fijo' : 'Editar pago fijo',
      saveLabel: payment == null ? 'Crear' : 'Guardar',
      savedMessage: payment == null ? 'Pago fijo creado' : 'Pago fijo guardado',
      deleteQuestion: '¿Eliminar este pago fijo?',
      onDelete: payment == null ? null : _delete,
      onSave: (api) {
        final body = {
          'name': _name.text.trim(),
          'amount': parseAmount(_amount.text, currency),
          'paymentFrecuencyId': _frecuencyId,
          'nextPaymentDate': toApiDate(_next),
        };
        return payment == null
            ? api.post('/recurrent-payments', {...body, 'currencyCode': _currency})
            : api.put('/recurrent-payments/${payment.id}', body);
      },
      children: [
        NameField(controller: _name, hint: 'Arriendo, internet, gimnasio'),
        AmountField(controller: _amount, currency: currency),
        if (payment == null) CurrencyField(value: _currency, onChanged: (c) => setState(() => _currency = c)),
        DropdownButtonFormField<int>(
          initialValue: _frecuencyId,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Cada cuánto'),
          items: [for (final f in _state.frecuencies) DropdownMenuItem(value: f.id, child: Text(f.name))],
          validator: (v) => v == null ? 'Elige cada cuánto se paga' : null,
          onChanged: (v) => setState(() => _frecuencyId = v),
        ),
        DateField(label: 'Próximo pago', value: _next, onChanged: (d) => setState(() => _next = d)),
      ],
    );
  }
}

/// Registra el gasto y avanza la fecha del próximo pago.
class PayEditor extends StatefulWidget {
  const PayEditor({super.key, required this.payment});

  final RecurrentPayment payment;

  @override
  State<PayEditor> createState() => _PayEditorState();
}

class _PayEditorState extends State<PayEditor> {
  DateTime _date = today();
  String? _pocketId;
  List<Pocket> _pockets = const [];

  @override
  void initState() {
    super.initState();
    _loadPockets();
  }

  Future<void> _loadPockets() async {
    try {
      final list = await AppScope.read(context).api.get('/pockets');
      if (!mounted) return;
      setState(
        () => _pockets = [
          for (final j in list) Pocket.fromJson(j),
        ].where((p) => p.currencyCode == widget.payment.currencyCode).toList(),
      );
    } on ApiException {
      // Se puede pagar igual, sin elegir bolsillo.
    }
  }

  @override
  Widget build(BuildContext context) {
    final payment = widget.payment;
    final amount = formatMoney(payment.amount, AppScope.read(context).currency(payment.currencyCode));
    return Editor(
      title: 'Registrar pago de ${payment.name}',
      saveLabel: 'Registrar pago',
      savedMessage: 'Pago registrado',
      onSave: (api) => api.post('/recurrent-payments/${payment.id}/pay', {
        'dueDate': toApiDate(payment.nextPaymentDate),
        'date': toApiDate(_date),
        'pocketId': _pocketId,
      }),
      children: [
        Text('Se registra un gasto de $amount por el vencimiento del ${shortDate(payment.nextPaymentDate)}.'),
        DateField(label: 'Fecha del pago', value: _date, onChanged: (d) => setState(() => _date = d)),
        if (_pockets.isNotEmpty)
          PocketField(pockets: _pockets, value: _pocketId, onChanged: (id) => setState(() => _pocketId = id)),
      ],
    );
  }
}
