import 'dart:math';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../app_state.dart';
import '../dates.dart';
import '../money.dart';
import '../widgets/editor.dart';
import '../widgets/loader.dart';
import '../widgets/month_picker.dart';

class TransactionsPage extends StatefulWidget {
  const TransactionsPage({super.key});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  static const _pageSize = 50;

  DateTime _month = DateTime(today().year, today().month);
  int? _typeId;
  int _pages = 1;

  /// Pide todas las páginas visibles, para que una edición no deje la lista a medias.
  Future<(List<Transaction>, int, List<Pocket>)> _load(ApiClient api) async {
    final query = {
      'from': toApiDate(_month),
      'to': toApiDate(DateTime(_month.year, _month.month + 1, 0)),
      'pageSize': '$_pageSize',
      if (_typeId != null) 'transactionTypeId': '$_typeId',
    };
    final results = await Future.wait([
      api.get('/pockets', {'includeInactive': 'true'}),
      for (var page = 1; page <= _pages; page++) api.get('/transactions', {...query, 'page': '$page'}),
    ]);
    final pages = [for (final j in results.skip(1)) Paged.fromJson(j, Transaction.fromJson)];
    return ([for (final p in pages) ...p.items], pages.last.total, [for (final j in results.first) Pocket.fromJson(j)]);
  }

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          children: [
            MonthPicker(
              month: _month,
              onChanged: (m) => setState(() {
                _month = m;
                _pages = 1;
              }),
            ),
            SegmentedButton<int?>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: null, label: Text('Todos')),
                ButtonSegment(value: TransactionTypes.expense, label: Text('Gastos')),
                ButtonSegment(value: TransactionTypes.income, label: Text('Ingresos')),
              ],
              selected: {_typeId},
              onSelectionChanged: (s) => setState(() {
                _typeId = s.first;
                _pages = 1;
              }),
            ),
          ],
        ),
      ),
      Expanded(
        child: Loader(
          deps: (_month, _typeId, _pages),
          load: _load,
          builder: (context, data) {
            final (items, total, pockets) = data;
            if (items.isEmpty) {
              return const Notice(
                title: 'Sin movimientos',
                message: 'No hay nada registrado con este filtro. Usa «Registrar» para añadir un gasto o un ingreso.',
              );
            }
            final names = {for (final p in pockets) p.id: p.name};
            return PageBody(
              children: [
                for (final (i, item) in items.indexed) ...[
                  if (i == 0 || items[i - 1].date != item.date)
                    Padding(
                      padding: const EdgeInsets.only(top: 20, bottom: 4),
                      child: Text(dayHeading(item.date), style: Theme.of(context).textTheme.titleMedium),
                    ),
                  TransactionTile(transaction: item, pocketName: names[item.pocketId]),
                ],
                if (items.length < total)
                  Padding(
                    padding: const EdgeInsets.only(top: 16),
                    child: Center(
                      child: OutlinedButton(
                        onPressed: () => setState(() => _pages++),
                        child: Text('Ver más (${total - items.length})'),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    ],
  );
}

class TransactionTile extends StatelessWidget {
  const TransactionTile({super.key, required this.transaction, this.pocketName, this.showDate = false});

  final Transaction transaction;
  final String? pocketName;
  final bool showDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final t = transaction;
    final kind = t.isIncome ? 'Ingreso' : 'Gasto';
    final details = [
      if (t.description != null) kind,
      if (showDate) shortDate(t.date),
      if (pocketName != null) 'en $pocketName',
    ];
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(t.description ?? kind, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: details.isEmpty ? null : Text(details.join(' '), maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Text(
        formatMoney(t.signedAmount, AppScope.of(context).currency(t.currencyCode), signed: true),
        style: theme.textTheme.titleMedium!.copyWith(color: t.isIncome ? theme.colorScheme.tertiary : null),
      ),
      onTap: () => showEditor(context, TransactionEditor(transaction: t)),
    );
  }
}

String _newExternalId() {
  final random = Random.secure();
  return 'app-${[for (var i = 0; i < 16; i++) random.nextInt(256).toRadixString(16).padLeft(2, '0')].join()}';
}

class TransactionEditor extends StatefulWidget {
  const TransactionEditor({super.key, this.transaction, this.typeId = TransactionTypes.expense, this.pocket});

  final Transaction? transaction;
  final int typeId;
  final Pocket? pocket;

  @override
  State<TransactionEditor> createState() => _TransactionEditorState();
}

class _TransactionEditorState extends State<TransactionEditor> {
  late final _state = AppScope.read(context);
  late final _original = widget.transaction;

  /// Fijo por formulario: si se pierde la respuesta y se guarda otra vez, la API no lo duplica.
  late final String? _externalId = _original == null ? _newExternalId() : _original.externalId;
  late int _typeId = _original?.typeId ?? widget.typeId;
  late String _currency = _original?.currencyCode ?? widget.pocket?.currencyCode ?? _state.preferredCurrency;
  late String? _pocketId = _original?.pocketId ?? widget.pocket?.id;
  late DateTime _date = _original?.date ?? today();
  late final _amount = TextEditingController(
    text: _original == null ? '' : editableAmount(_original.amount, _state.currency(_currency)),
  );
  late final _description = TextEditingController(text: _original?.description);
  List<Pocket>? _pockets;

  @override
  void initState() {
    super.initState();
    _loadPockets();
  }

  Future<void> _loadPockets() async {
    try {
      final list = await AppScope.read(context).api.get('/pockets', {'includeInactive': 'true'});
      if (mounted) setState(() => _pockets = [for (final j in list) Pocket.fromJson(j)]);
    } on ApiException {
      // Sin la lista se puede guardar igual; se conserva el bolsillo que ya tenía.
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final original = _original;
    final currency = _state.currency(_currency);
    final options = _pockets
        ?.where((p) => p.currencyCode == _currency && (p.isActive || p.id == original?.pocketId))
        .toList();
    return Editor(
      title: original == null ? 'Registrar movimiento' : 'Editar movimiento',
      saveLabel: 'Guardar',
      savedMessage: 'Movimiento guardado',
      deleteQuestion: '¿Eliminar este movimiento?',
      onDelete: original == null ? null : (api) => api.delete('/transactions/${original.id}'),
      onSave: (api) async {
        final body = {
          'amount': parseAmount(_amount.text, currency),
          'transactionTypeId': _typeId,
          'date': toApiDate(_date),
          'currencyCode': _currency,
          'pocketId': _pocketId,
          'recurrentPaymentId': original?.recurrentPaymentId,
          'description': optionalText(_description),
          'externalId': _externalId,
        };
        original == null ? await api.post('/transactions', body) : await api.put('/transactions/${original.id}', body);
        _state.preferredCurrency = _currency;
      },
      children: [
        SegmentedButton<int>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(value: TransactionTypes.expense, label: Text('Gasto')),
            ButtonSegment(value: TransactionTypes.income, label: Text('Ingreso')),
          ],
          selected: {_typeId},
          onSelectionChanged: (s) => setState(() => _typeId = s.first),
        ),
        AmountField(controller: _amount, currency: currency, autofocus: original == null),
        DescriptionField(controller: _description),
        DateField(value: _date, onChanged: (d) => setState(() => _date = d)),
        // La moneda de un pago fijo debe coincidir con la del pago.
        if (original?.recurrentPaymentId == null)
          CurrencyField(
            value: _currency,
            onChanged: (c) => setState(() {
              if (c != _currency) _pocketId = null;
              _currency = c;
            }),
          ),
        if (options != null && options.isNotEmpty)
          PocketField(pockets: options, value: _pocketId, onChanged: (id) => setState(() => _pocketId = id)),
      ],
    );
  }
}
