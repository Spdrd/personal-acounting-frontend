import 'package:flutter/material.dart';

import '../app_state.dart';
import '../dates.dart';
import '../money.dart';
import '../projection.dart';

/// Proyección de una moneda: un bloque por mes, en columnas si hay espacio.
class ProjectionSection extends StatelessWidget {
  const ProjectionSection({super.key, required this.currencyCode, required this.months, required this.showCurrency});

  final String currencyCode;
  final List<MonthProjection> months;
  final bool showCurrency;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (showCurrency)
        Padding(
          padding: const EdgeInsets.only(top: 16),
          child: Text(AppScope.of(context).currency(currencyCode).name, style: Theme.of(context).textTheme.titleMedium),
        ),
      LayoutBuilder(
        builder: (context, box) {
          final blocks = [for (final m in months) _MonthBlock(projection: m, currencyCode: currencyCode)];
          if (box.maxWidth < 600) return Column(children: blocks);
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, block) in blocks.indexed) ...[
                if (i > 0) const SizedBox(width: 40),
                Expanded(child: block),
              ],
            ],
          );
        },
      ),
    ],
  );
}

class _MonthBlock extends StatelessWidget {
  const _MonthBlock({required this.projection, required this.currencyCode});

  final MonthProjection projection;
  final String currencyCode;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final currency = AppScope.of(context).currency(currencyCode);
    final p = projection;
    Widget row(String label, int amount, {TextStyle? style}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: style)),
          const SizedBox(width: 12),
          Text(formatMoney(amount, currency), style: style),
        ],
      ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('${monthName(p.month)} terminaría con'),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              formatMoney(p.finalBalance, currency),
              style: theme.textTheme.headlineSmall!.copyWith(
                color: p.finalBalance < 0 ? theme.colorScheme.error : null,
              ),
            ),
          ),
          const SizedBox(height: 8),
          if (p.income > 0) row('Ingresos registrados', p.income),
          row('Gastos registrados', p.spent),
          row('Pagos fijos pendientes${p.fixedCount == 0 ? '' : ' (${p.fixedCount})'}', p.fixed),
          if (p.hasBudget) row('Resto del presupuesto', p.budgetLeft),
          const Divider(height: 12),
          row('Gasto previsto', p.expense, style: theme.textTheme.titleMedium),
          if (!p.hasBudget)
            Text(
              'Sin presupuesto este mes: no incluye otros gastos.',
              style: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}
