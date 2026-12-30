import 'package:flutter/material.dart';

import '../app_state.dart';
import '../widgets/editor.dart';
import 'pockets_page.dart';
import 'recurrent_page.dart';
import 'summary_page.dart';
import 'transactions_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  static const _pages = [
    (label: 'Resumen', icon: Icons.donut_small_outlined, page: SummaryPage()),
    (label: 'Movimientos', icon: Icons.swap_vert, page: TransactionsPage()),
    (label: 'Bolsillos', icon: Icons.savings_outlined, page: PocketsPage()),
    (label: 'Pagos fijos', icon: Icons.event_repeat_outlined, page: RecurrentPage()),
  ];

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 700;
    final (label, create) = switch (_index) {
      2 => ('Nuevo bolsillo', const PocketEditor() as Widget),
      3 => ('Nuevo pago fijo', const RecurrentEditor()),
      _ => ('Registrar', const TransactionEditor()),
    };
    return Scaffold(
      appBar: AppBar(title: Text(_pages[_index].label), actions: const [_AccountMenu(), SizedBox(width: 8)]),
      body: Row(
        children: [
          if (wide)
            NavigationRail(
              backgroundColor: Colors.transparent,
              selectedIndex: _index,
              onDestinationSelected: _select,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final p in _pages) NavigationRailDestination(icon: Icon(p.icon), label: Text(p.label)),
              ],
            ),
          Expanded(child: _pages[_index].page),
        ],
      ),
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _select,
              destinations: [for (final p in _pages) NavigationDestination(icon: Icon(p.icon), label: p.label)],
            ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => showEditor(context, create),
        icon: const Icon(Icons.add),
        label: Text(label),
      ),
    );
  }
}

class _AccountMenu extends StatelessWidget {
  const _AccountMenu();

  @override
  Widget build(BuildContext context) {
    final state = AppScope.of(context);
    return MenuAnchor(
      menuChildren: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(state.user.name, style: Theme.of(context).textTheme.titleMedium),
              Text(state.user.email),
            ],
          ),
        ),
        MenuItemButton(
          leadingIcon: const Icon(Icons.logout),
          onPressed: state.logout,
          child: const Text('Cerrar sesión'),
        ),
      ],
      builder: (context, menu, _) => IconButton(
        tooltip: 'Cuenta',
        icon: const Icon(Icons.account_circle_outlined),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}
