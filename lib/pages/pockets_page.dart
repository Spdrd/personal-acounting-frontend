import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app_state.dart';
import '../dates.dart';
import '../money.dart';
import '../widgets/editor.dart';
import '../widgets/loader.dart';
import '../widgets/money_strip.dart';
import 'transactions_page.dart';

void openPocket(BuildContext context, String id) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => PocketPage(id: id)));

class PocketsPage extends StatelessWidget {
  const PocketsPage({super.key});

  @override
  Widget build(BuildContext context) => Loader(
    load: (api) async => [
      for (final j in await api.get('/pockets', {'includeInactive': 'true'})) Pocket.fromJson(j),
    ],
    builder: (context, pockets) {
      if (pockets.isEmpty) {
        return Notice(
          title: 'Aparta dinero con un nombre',
          message: 'Un bolsillo guarda parte de tu dinero para algo concreto, como un viaje o una emergencia.',
          action: 'Crear bolsillo',
          onAction: () => showEditor(context, const PocketEditor()),
        );
      }
      final colors = pocketColors(pockets);
      final inactive = pockets.where((p) => !p.isActive);
      return PageBody(
        children: [
          for (final p in pockets.where((p) => p.isActive)) _PocketTile(pocket: p, color: colors[p.id]!),
          if (inactive.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Archivados', style: Theme.of(context).textTheme.titleMedium),
            for (final p in inactive) _PocketTile(pocket: p, color: colors[p.id]!),
          ],
        ],
      );
    },
  );
}

class _PocketTile extends StatelessWidget {
  const _PocketTile({required this.pocket, required this.color});

  final Pocket pocket;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InkWell(
      onTap: () => openPocket(context, pocket.id),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 12,
                decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _PocketFigures(pocket: pocket, color: color, amountStyle: theme.textTheme.titleLarge!),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PocketFigures extends StatelessWidget {
  const _PocketFigures({required this.pocket, required this.color, required this.amountStyle, this.showName = true});

  final Pocket pocket;
  final Color color;
  final TextStyle amountStyle;
  final bool showName;

  @override
  Widget build(BuildContext context) {
    final currency = AppScope.of(context).currency(pocket.currencyCode);
    final target = pocket.targetAmount;
    final error = Theme.of(context).colorScheme.error;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (showName) Text(pocket.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            formatMoney(pocket.balance, currency),
            style: pocket.balance < 0 ? amountStyle.copyWith(color: error) : amountStyle,
          ),
        ),
        if (target != null) ...[
          const SizedBox(height: 8),
          ProgressLine(value: pocket.balance / target, color: color),
          const SizedBox(height: 6),
          Text(
            pocket.balance >= target
                ? 'Meta de ${formatMoney(target, currency)} cumplida'
                : 'Faltan ${formatMoney(target - pocket.balance, currency)} para ${formatMoney(target, currency)}',
          ),
        ],
      ],
    );
  }
}

/// Seguimiento de un bolsillo: saldo, meta y todo lo que lo movió.
class PocketPage extends StatelessWidget {
  const PocketPage({super.key, required this.id});

  static const _limit = 100;

  final String id;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Bolsillo')),
    body: Loader(
      load: (api) async {
        final results = await Future.wait([
          api.get('/pockets', {'includeInactive': 'true'}),
          api.get('/pockets/$id/movements', {'pageSize': '$_limit'}),
          api.get('/transactions', {'pocketId': id, 'pageSize': '$_limit'}),
        ]);
        return (
          pockets: [for (final j in results[0]) Pocket.fromJson(j)],
          movements: Paged.fromJson(results[1], PocketMovement.fromJson),
          transactions: Paged.fromJson(results[2], Transaction.fromJson),
        );
      },
      builder: (context, data) {
        final pocket = data.pockets.where((p) => p.id == id).firstOrNull;
        if (pocket == null) return const Notice(message: 'Este bolsillo ya no existe.');
        final color = pocketColors(data.pockets)[id]!;
        final theme = Theme.of(context);
        final history =
            <({DateTime date, DateTime createdAt, Widget tile})>[
              for (final m in data.movements.items)
                (date: m.date, createdAt: m.createdAt, tile: _MovementTile(pocket: pocket, movement: m)),
              for (final t in data.transactions.items)
                (date: t.date, createdAt: t.createdAt, tile: TransactionTile(transaction: t, showDate: true)),
            ]..sort((a, b) {
              final byDate = b.date.compareTo(a.date);
              return byDate != 0 ? byDate : b.createdAt.compareTo(a.createdAt);
            });
        return PageBody(
          children: [
            Row(
              children: [
                Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(pocket.name, style: theme.textTheme.headlineSmall)),
                IconButton(
                  tooltip: 'Editar bolsillo',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => showEditor(context, PocketEditor(pocket: pocket)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _PocketFigures(pocket: pocket, color: color, amountStyle: theme.textTheme.displaySmall!, showName: false),
            const SizedBox(height: 20),
            if (pocket.isActive)
              Wrap(
                spacing: 12,
                runSpacing: 8,
                children: [
                  FilledButton(
                    onPressed: () => showEditor(context, MovementEditor(pocket: pocket, release: false)),
                    child: const Text('Apartar'),
                  ),
                  OutlinedButton(
                    onPressed: () => showEditor(context, MovementEditor(pocket: pocket, release: true)),
                    child: const Text('Liberar'),
                  ),
                  OutlinedButton(
                    onPressed: () => showEditor(context, TransactionEditor(pocket: pocket)),
                    child: const Text('Registrar gasto'),
                  ),
                ],
              )
            else
              const Text('Archivado. Edítalo para volver a usarlo.'),
            const SizedBox(height: 28),
            Text('Historial', style: theme.textTheme.titleLarge),
            if (history.isEmpty)
              const Padding(padding: EdgeInsets.only(top: 12), child: Text('Todavía no apartas dinero aquí.')),
            for (final entry in history) entry.tile,
            if (data.movements.total > _limit || data.transactions.total > _limit)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('El historial muestra solo lo más reciente. El saldo incluye todo.'),
              ),
          ],
        );
      },
    ),
  );
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({required this.pocket, required this.movement});

  final Pocket pocket;
  final PocketMovement movement;

  @override
  Widget build(BuildContext context) {
    final kind = movement.amount > 0 ? 'Apartado' : 'Liberado';
    return ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(movement.description ?? kind, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(movement.description == null ? shortDate(movement.date) : '$kind ${shortDate(movement.date)}'),
      trailing: Text(
        formatMoney(movement.amount, AppScope.of(context).currency(pocket.currencyCode), signed: true),
        style: Theme.of(context).textTheme.titleMedium,
      ),
      onTap: () => showEditor(context, MovementEditor(pocket: pocket, release: false, movement: movement)),
    );
  }
}

class PocketEditor extends StatefulWidget {
  const PocketEditor({super.key, this.pocket});

  final Pocket? pocket;

  @override
  State<PocketEditor> createState() => _PocketEditorState();
}

class _PocketEditorState extends State<PocketEditor> {
  late final _state = AppScope.read(context);
  late String _currency = widget.pocket?.currencyCode ?? _state.preferredCurrency;
  late bool _isActive = widget.pocket?.isActive ?? true;
  late final _name = TextEditingController(text: widget.pocket?.name);
  late final _target = TextEditingController(
    text: switch (widget.pocket?.targetAmount) {
      final target? => editableAmount(target, _state.currency(_currency)),
      null => '',
    },
  );

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pocket = widget.pocket;
    final currency = _state.currency(_currency);
    return Editor(
      title: pocket == null ? 'Nuevo bolsillo' : 'Editar bolsillo',
      saveLabel: pocket == null ? 'Crear' : 'Guardar',
      savedMessage: pocket == null ? 'Bolsillo creado' : 'Bolsillo guardado',
      onSave: (api) {
        final body = {
          'name': _name.text.trim(),
          'targetAmount': _target.text.trim().isEmpty ? null : parseAmount(_target.text, currency),
        };
        return pocket == null
            ? api.post('/pockets', {...body, 'currencyCode': _currency})
            : api.put('/pockets/${pocket.id}', {...body, 'isActive': _isActive});
      },
      children: [
        NameField(controller: _name, hint: 'Viaje, emergencias, arriendo'),
        AmountField(controller: _target, currency: currency, label: 'Meta (opcional)', optional: true),
        if (pocket == null)
          CurrencyField(value: _currency, onChanged: (c) => setState(() => _currency = c))
        else
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('En uso'),
            subtitle: const Text('Apágalo para archivar el bolsillo sin perder su historial'),
            value: _isActive,
            onChanged: (v) => setState(() => _isActive = v),
          ),
      ],
    );
  }
}

/// Aparta o libera dinero. La API no edita movimientos: uno existente solo se puede eliminar.
class MovementEditor extends StatefulWidget {
  const MovementEditor({super.key, required this.pocket, required this.release, this.movement});

  final Pocket pocket;
  final bool release;
  final PocketMovement? movement;

  @override
  State<MovementEditor> createState() => _MovementEditorState();
}

class _MovementEditorState extends State<MovementEditor> {
  final _amount = TextEditingController();
  final _description = TextEditingController();
  DateTime _date = today();

  @override
  void dispose() {
    _amount.dispose();
    _description.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pocket = widget.pocket;
    final currency = AppScope.read(context).currency(pocket.currencyCode);
    final path = '/pockets/${pocket.id}/movements';
    if (widget.movement case final movement?) {
      return Editor(
        title: '¿Eliminar este movimiento?',
        saveLabel: 'Eliminar',
        savedMessage: 'Movimiento eliminado',
        onSave: (api) => api.delete('$path/${movement.id}'),
        children: [
          Text(
            '${movement.amount > 0 ? 'Apartaste' : 'Liberaste'} ${formatMoney(movement.amount.abs(), currency)} '
            'el ${shortDate(movement.date)}. Al eliminarlo, el saldo del bolsillo se recalcula.',
          ),
        ],
      );
    }
    final release = widget.release;
    return Editor(
      title: release ? 'Liberar de ${pocket.name}' : 'Apartar en ${pocket.name}',
      saveLabel: release ? 'Liberar' : 'Apartar',
      savedMessage: release ? 'Dinero liberado' : 'Dinero apartado',
      onSave: (api) {
        final amount = parseAmount(_amount.text, currency)!;
        return api.post(path, {
          'amount': release ? -amount : amount,
          'date': toApiDate(_date),
          'description': optionalText(_description),
        });
      },
      children: [
        Text(
          release
              ? 'El dinero vuelve a estar disponible. No cuenta como ingreso.'
              : 'El dinero sigue siendo tuyo, pero deja de estar disponible. No cuenta como gasto.',
        ),
        AmountField(controller: _amount, currency: currency, autofocus: true),
        DescriptionField(controller: _description),
        DateField(value: _date, onChanged: (d) => setState(() => _date = d)),
      ],
    );
  }
}
