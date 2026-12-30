import 'package:flutter/material.dart';

import '../api/models.dart';
import '../money.dart';
import '../theme.dart';

/// Color fijo de cada bolsillo, según su orden de creación.
Map<String, Color> pocketColors(List<Pocket> pockets) {
  final sorted = [...pockets]..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  return {for (final (i, p) in sorted.indexed) p.id: Notes.pockets[i % Notes.pockets.length]};
}

class MoneyPart {
  const MoneyPart(this.label, this.amount, this.color, {this.onTap});

  final String label;
  final int amount;
  final Color color;
  final VoidCallback? onTap;
}

/// Todo el dinero como una sola franja, cortada a escala entre lo disponible y cada bolsillo.
class MoneyStrip extends StatelessWidget {
  const MoneyStrip({super.key, required this.parts, required this.currency});

  final List<MoneyPart> parts;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final visible = parts.where((p) => p.amount > 0).toList();
    final total = visible.fold(0, (sum, p) => sum + p.amount);
    if (total == 0) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        height: 104,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, part) in visible.indexed) ...[
              if (i > 0) const SizedBox(width: 3),
              Expanded(
                // Un mínimo del 1 % mantiene visibles los bolsillos pequeños.
                flex: (part.amount * 1000 / total).round().clamp(10, 1000),
                child: _Segment(part: part, currency: currency),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Segment extends StatelessWidget {
  const _Segment({required this.part, required this.currency});

  final MoneyPart part;
  final Currency currency;

  @override
  Widget build(BuildContext context) {
    final amount = formatMoney(part.amount, currency);
    return Tooltip(
      message: '${part.label}: $amount',
      child: Material(
        color: part.color,
        child: InkWell(
          onTap: part.onTap,
          child: LayoutBuilder(
            builder: (context, box) => box.maxWidth < 104
                ? const SizedBox.expand()
                : Padding(
                    padding: const EdgeInsets.all(12),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(color: Colors.white),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          Text(part.label),
                          Text(amount, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                        ],
                      ),
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// Barra de avance hacia una meta o de consumo de un límite.
class ProgressLine extends StatelessWidget {
  const ProgressLine({super.key, required this.value, required this.color});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(3),
    child: LinearProgressIndicator(
      value: value.clamp(0, 1),
      minHeight: 8,
      color: color,
      backgroundColor: color.withValues(alpha: 0.18),
    ),
  );
}
