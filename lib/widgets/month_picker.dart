import 'package:flutter/material.dart';

import '../dates.dart';

class MonthPicker extends StatelessWidget {
  const MonthPicker({super.key, required this.month, required this.onChanged});

  final DateTime month;
  final ValueChanged<DateTime> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      IconButton(
        tooltip: 'Mes anterior',
        icon: const Icon(Icons.chevron_left),
        onPressed: () => onChanged(DateTime(month.year, month.month - 1)),
      ),
      Text(monthName(month), style: Theme.of(context).textTheme.titleMedium),
      IconButton(
        tooltip: 'Mes siguiente',
        icon: const Icon(Icons.chevron_right),
        onPressed: () => onChanged(DateTime(month.year, month.month + 1)),
      ),
    ],
  );
}
