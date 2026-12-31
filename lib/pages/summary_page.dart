import 'package:flutter/material.dart';

import '../api/models.dart';
import '../app_state.dart';
import '../dates.dart';
import '../money.dart';
import '../projection.dart';
import '../theme.dart';
import '../widgets/editor.dart';
import '../widgets/loader.dart';
import '../widgets/money_strip.dart';
import '../widgets/month_picker.dart';
import '../widgets/projection_section.dart';
import 'pockets_page.dart';
import 'recurrent_page.dart';
import 'transactions_page.dart';

class SummaryPage extends StatefulWidget {
  const SummaryPage({super.key});

  @override
  State<SummaryPage> createState() => _SummaryPageState();
}

class _SummaryPageState extends State<SummaryPage> {
  DateTime _month = DateTime(today().year, today().month);

  @override
  Widget build(BuildContext context) => Loader(
    deps: _month,
    load: (api) async {
      final frecuencies = AppScope.read(context).frecuencies;
      final day = today();
      final current = DateTime(day.year, day.month);
      final next = DateTime(day.year, day.month + 1);
      // La proyección siempre es de este mes y el próximo, aunque se consulte otro.
      final months = {_month, current, next}.toList();
      final results = await Future.wait([
        api.get('/pockets', {'includeInactive': 'true'}),
        api.get('/budgets', {'month': toApiDate(_month)}),
        api.get('/recurrent-payments'),
        for (final m in months) api.get('/summary', {'month': toApiDate(m)}),
      ]);
      final payments = [for (final j in results[2]) RecurrentPayment.fromJson(j)];
      final summaries = {
        for (final (i, m) in months.indexed)
          m: [for (final j in results[3 + i]['currencies']) CurrencySummary.fromJson(j)],
      };
      final dueLimit = DateTime(day.year, day.month, day.day + 7);
      return (
        currencies: summaries[_month]!,
        pockets: [for (final j in results[0]) Pocket.fromJson(j)],
        budgets: [for (final j in results[1]) Budget.fromJson(j)],
        due: payments.where((p) => !p.nextPaymentDate.isAfter(dueLimit)).toList(),
        projections: {
          for (final code in {
            for (final c in [...summaries[current]!, ...summaries[next]!]) c.currencyCode,
            for (final p in payments) p.currencyCode,
          })
            code: project(
              month: current,
              current: summaries[current]!.where((c) => c.currencyCode == code).firstOrNull,
              next: summaries[next]!.where((c) => c.currencyCode == code).firstOrNull,
              payments: payments.where((p) => p.currencyCode == code),
              frecuencies: frecuencies,
            ),
        },
      );
    },
    builder: (context, data) {
      if (data.currencies.isEmpty && data.pockets.isEmpty && data.due.isEmpty) {
        return Notice(
          title: 'Empieza por lo que tienes hoy',
          message: 'Registra tu dinero actual como un ingreso. Desde ahí verás cuánto te queda y cuánto apartas.',
          action: 'Registrar ingreso',
          onAction: () => showEditor(context, const TransactionEditor(typeId: TransactionTypes.income)),
        );
      }
      final colors = pocketColors(data.pockets);
      return PageBody(
        children: [
          for (final summary in data.currencies) ...[
            _Balance(
              summary: summary,
              pockets: data.pockets.where((p) => p.currencyCode == summary.currencyCode).toList(),
              colors: colors,
            ),
            const SizedBox(height: 32),
          ],
          if (data.due.isNotEmpty) ...[
            Text('Pagos pendientes', style: Theme.of(context).textTheme.titleLarge),
            for (final payment in data.due) RecurrentTile(payment: payment),
            const SizedBox(height: 32),
          ],
          if (data.projections.isNotEmpty) ...[
            Text('Proyección', style: Theme.of(context).textTheme.titleLarge),
            const Text(
              'Tu dinero total al cierre de cada mes, bolsillos incluidos. Solo cuenta ingresos ya registrados.',
            ),
            for (final MapEntry(key: code, value: months) in data.projections.entries)
              ProjectionSection(currencyCode: code, months: months, showCurrency: data.projections.length > 1),
            const SizedBox(height: 32),
          ],
          Transform.translate(
            offset: const Offset(-12, 0),
            child: MonthPicker(month: _month, onChanged: (m) => setState(() => _month = m)),
          ),
          for (final summary in data.currencies)
            _Month(
              summary: summary,
              month: _month,
              budget: data.budgets.where((b) => b.currencyCode == summary.currencyCode).firstOrNull,
              showCurrency: data.currencies.length > 1,
            ),
          if (!data.currencies.any((c) => c.budget != null))
            Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                padding: const EdgeInsets.only(top: 12),
                child: OutlinedButton(
                  onPressed: () => showEditor(context, BudgetEditor(month: _month)),
                  child: const Text('Definir presupuesto'),
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _Balance extends StatelessWidget {
  const _Balance({required this.summary, required this.pockets, required this.colors});

  final CurrencySummary summary;
  final List<Pocket> pockets;
  final Map<String, Color> colors;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = AppScope.of(context).currency(summary.currencyCode);
    final parts = [
      MoneyPart('Disponible', summary.available, Notes.violet),
      for (final p in pockets.where((p) => p.balance != 0))
        MoneyPart(p.name, p.balance, colors[p.id]!, onTap: () => openPocket(context, p.id)),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Tienes en total', style: theme.textTheme.bodyLarge),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(formatMoney(summary.balance, currency), style: theme.textTheme.displaySmall),
        ),
        const SizedBox(height: 16),
        MoneyStrip(parts: parts, currency: currency),
        const SizedBox(height: 8),
        for (final part in parts)
          InkWell(
            onTap: part.onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(color: part.color, borderRadius: BorderRadius.circular(3)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(part.label, overflow: TextOverflow.ellipsis)),
                  const SizedBox(width: 12),
                  Text(formatMoney(part.amount, currency), style: theme.textTheme.titleMedium),
                ],
              ),
            ),
          ),
        if (summary.available < 0)
          Text(
            'Tus bolsillos suman ${formatMoney(-summary.available, currency)} más de lo que tienes. '
            'Libera dinero de alguno o registra el ingreso que falta.',
            style: TextStyle(color: theme.colorScheme.error),
          ),
      ],
    );
  }
}

class _Month extends StatelessWidget {
  const _Month({required this.summary, required this.month, required this.budget, required this.showCurrency});

  final CurrencySummary summary;
  final DateTime month;
  final Budget? budget;
  final bool showCurrency;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = AppScope.of(context).currency(summary.currencyCode);
    final limit = budget?.amount;
    final remaining = limit == null ? 0 : limit - summary.monthExpense;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (showCurrency) Text(currency.name, style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _Figure('Ingresos', formatMoney(summary.monthIncome, currency), theme.colorScheme.tertiary),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _Figure('Gastos', formatMoney(summary.monthExpense, currency), theme.colorScheme.onSurface),
              ),
            ],
          ),
          if (limit != null) ...[
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(child: Text('Presupuesto de ${formatMoney(limit, currency)}')),
                TextButton(
                  onPressed: () => showEditor(context, BudgetEditor(month: month, budget: budget)),
                  child: const Text('Cambiar'),
                ),
              ],
            ),
            ProgressLine(
              value: summary.monthExpense / limit,
              color: remaining < 0 ? theme.colorScheme.error : theme.colorScheme.primary,
            ),
            const SizedBox(height: 8),
            Text(
              remaining < 0
                  ? 'Te pasaste por ${formatMoney(-remaining, currency)}'
                  : 'Te quedan ${formatMoney(remaining, currency)}',
              style: remaining < 0 ? TextStyle(color: theme.colorScheme.error) : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.label, this.value, this.color);

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value, style: Theme.of(context).textTheme.titleLarge!.copyWith(color: color)),
      ),
    ],
  );
}

class BudgetEditor extends StatefulWidget {
  const BudgetEditor({super.key, required this.month, this.budget});

  final DateTime month;
  final Budget? budget;

  @override
  State<BudgetEditor> createState() => _BudgetEditorState();
}

class _BudgetEditorState extends State<BudgetEditor> {
  late final _state = AppScope.read(context);
  late String _currency = widget.budget?.currencyCode ?? _state.preferredCurrency;
  late final _amount = TextEditingController(
    text: widget.budget == null ? '' : editableAmount(widget.budget!.amount, _state.currency(_currency)),
  );

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final budget = widget.budget;
    final currency = _state.currency(_currency);
    return Editor(
      title: 'Presupuesto de ${monthName(widget.month).toLowerCase()}',
      saveLabel: 'Guardar',
      savedMessage: 'Presupuesto guardado',
      deleteQuestion: '¿Eliminar este presupuesto?',
      onDelete: budget == null ? null : (api) => api.delete('/budgets/${budget.id}'),
      onSave: (api) {
        final amount = parseAmount(_amount.text, currency);
        return budget == null
            ? api.post('/budgets', {'amount': amount, 'currencyCode': _currency, 'month': toApiDate(widget.month)})
            : api.put('/budgets/${budget.id}', {'amount': amount});
      },
      children: [
        AmountField(controller: _amount, currency: currency, label: 'Máximo para gastar en el mes', autofocus: true),
        if (budget == null) CurrencyField(value: _currency, onChanged: (c) => setState(() => _currency = c)),
      ],
    );
  }
}
