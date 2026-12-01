import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/services/sync_service.dart';
import '../orcamentos/orcamentos_screen.dart';
import 'dashboard_screen.dart';

import '../categorias/categorias_screen.dart';
import '../carteiras/carteiras_screen.dart';
import '../transacoes/transacoes_screen.dart';

class HomeScreen extends StatefulWidget {
  final Future<void> Function()? onLogout;
  const HomeScreen({super.key, this.onLogout});

  @override
  State<HomeScreen> createState() =>
      _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int selectedIndex = 0;

  final List<Widget> screens = const [
    DashboardScreen(),
    TransacoesScreen(),
    CarteirasScreen(),
    CategoriasScreen(),
    OrcamentosScreen(),
  ];

  final List<String> titles = const [
    'Saldo Claro',
    'Transações',
    'Carteiras',
    'Categorias',
    'Orçamentos',
  ];

  Future<void> mostrarSync(BuildContext context, SyncService sync) async {
    await showDialog<void>(context: context, builder: (ctx) => ListenableBuilder(
      listenable: sync,
      builder: (_, _) => AlertDialog(
        title: const Text('Sincronização'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(!sync.enabled ? 'Modo local de demonstração. Configure o Supabase para sincronizar.' : sync.busy ? 'Sincronizando...' : sync.error == null ? 'Pronto para sincronizar' : 'Não foi possível sincronizar.'),
          Text('${sync.pending} registros pendentes'),
          if (sync.lastSync != null) Text('Última sincronização: ${sync.lastSync!.toLocal()}'),
          if (sync.error != null) SelectableText(sync.error!),
        ])),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx),child: const Text('Fechar')), if (sync.enabled) FilledButton(onPressed: sync.busy ? null : () => sync.sync(),child: const Text('Sincronizar agora'))],
      ),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final sync = context.read<SyncService>();
    return Scaffold(
      appBar: AppBar(
        title: Text(titles[selectedIndex]),
        actions: [
          ListenableBuilder(
            listenable: sync,
            builder: (context, _) => IconButton(
              tooltip: !sync.enabled ? 'Modo local • ${sync.pending} pendentes' : sync.busy ? 'Sincronizando' : sync.error != null ? 'Falha de sincronização' : '${sync.pending} pendentes',
              icon: Badge.count(
                count: sync.pending,
                isLabelVisible: sync.pending > 0,
                child: Icon(!sync.enabled ? Icons.cloud_off : sync.busy ? Icons.sync : sync.error != null ? Icons.sync_problem : sync.pending > 0 ? Icons.cloud_upload_outlined : Icons.cloud_done_outlined),
              ),
              onPressed: () => mostrarSync(context, sync),
            ),
          ),
          if (widget.onLogout != null) IconButton(tooltip: 'Sair',icon: const Icon(Icons.logout), onPressed: () async { final ok = await showDialog<bool>(context: context,builder: (ctx) => AlertDialog(title: const Text('Sair da conta?'),content: const Text('Seus dados locais ficam associados à sua conta. Para entrar novamente será necessária internet.'),actions: [TextButton(onPressed: () => Navigator.pop(ctx,false),child: const Text('Cancelar')),FilledButton(onPressed: () => Navigator.pop(ctx,true),child: const Text('Sair'))])); if (ok == true && mounted) { try { await widget.onLogout!(); } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível sair: $e'))); } } }),
        ],
      ),
      body: screens[selectedIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: (index) {
          setState(() {
            selectedIndex = index;
          });
        },
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            label: 'Início',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Extrato',
          ),
          NavigationDestination(
            icon: Icon(Icons.wallet_outlined),
            label: 'Carteiras',
          ),
          NavigationDestination(
            icon: Icon(Icons.category_outlined),
            label: 'Categorias',
          ),
          NavigationDestination(
            icon: Icon(Icons.pie_chart_outline),
            label: 'Limites',
          ),
        ],
      ),
    );
  }
}