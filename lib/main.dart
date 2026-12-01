import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/database/app_database.dart';
import 'core/theme/app_theme.dart';
import 'core/services/receipt_service.dart';
import 'core/services/sync_service.dart';
import 'core/services/budget_alerts.dart';
import 'repositories/categoria_repository.dart';
import 'repositories/carteira_repository.dart';
import 'repositories/transacao_repository.dart';
import 'repositories/orcamento_repository.dart';
import 'cubits/categoria/categoria_cubit.dart';
import 'cubits/carteira/carteira_cubit.dart';
import 'cubits/transacao/transacao_cubit.dart';
import 'cubits/orcamento/orcamento_cubit.dart';
import 'screens/home/home_screen.dart';
import 'screens/auth/login_screen.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const url = String.fromEnvironment('SUPABASE_URL');
  const key = String.fromEnvironment('SUPABASE_ANON_KEY');
  SupabaseClient? client;
  String? startupError;
  if (url.isNotEmpty || key.isNotEmpty) {
    try {
      if (url.isEmpty || key.isEmpty) throw StateError('Informe URL e chave pública do Supabase.');
      await Supabase.initialize(url: url, anonKey: key);
      client = Supabase.instance.client;
    } catch (e) { startupError = 'Falha ao inicializar Supabase: $e'; }
  }
  runApp(SaldoClaroApp(client: client, startupError: startupError));
}

class SaldoClaroApp extends StatefulWidget {
  final SupabaseClient? client;
  final String? startupError;
  const SaldoClaroApp({super.key,this.client,this.startupError});
  @override
  State<SaldoClaroApp> createState() => _SaldoClaroAppState();
}
class _SaldoClaroAppState extends State<SaldoClaroApp> {
  final database = AppDatabase();
  final messenger = GlobalKey<ScaffoldMessengerState>();
  StreamSubscription<AuthState>? auth;
  String? userId;
  @override
  void initState() {
    super.initState();
    final client = widget.client;
    userId = client == null ? 'usuario_local' : client.auth.currentSession?.user.id;
    auth = client?.auth.onAuthStateChange.listen((event) {
      if (!mounted) return;
      final next = event.event == AuthChangeEvent.signedOut ? null : event.session?.user.id ?? client.auth.currentSession?.user.id;
      if (next != userId) setState(() => userId = next);
    }, onError: (Object _) { /* A sessão local continua disponível offline. */ });
  }
  @override
  void dispose() { auth?.cancel(); database.close(); super.dispose(); }
  @override
  Widget build(BuildContext context) => MaterialApp(title: 'Saldo Claro', debugShowCheckedModeBanner: false, theme: AppTheme.light, scaffoldMessengerKey: messenger,
    home: widget.startupError != null ? Scaffold(body: Center(child: Padding(padding: const EdgeInsets.all(24),child: Text(widget.startupError!)))) : userId == null ? LoginScreen(client: widget.client!) : UserWorkspace(key: ValueKey(userId),db: database,userId: userId!,client: widget.client,messenger: messenger));
}

class UserWorkspace extends StatefulWidget {
  final AppDatabase db;
  final String userId;
  final SupabaseClient? client;
  final GlobalKey<ScaffoldMessengerState> messenger;
  const UserWorkspace({super.key,required this.db,required this.userId,required this.client,required this.messenger});
  @override
  State<UserWorkspace> createState() => _UserWorkspaceState();
}
class _UserWorkspaceState extends State<UserWorkspace> {
  late final ReceiptService receipts;
  late final SyncService sync;
  late final BudgetAlerts alerts;
  late final OrcamentoRepository budgets;
  @override
  void initState() {
    super.initState();
    receipts = ReceiptService(widget.db,widget.userId,widget.client);
    sync = SyncService(widget.db,widget.userId,widget.client,receipts)..start();
    budgets = OrcamentoRepository(widget.db,userId: widget.userId);
    alerts = BudgetAlerts(widget.db,budgets,(message) { if (mounted) widget.messenger.currentState?.showSnackBar(SnackBar(content: Text(message))); });
    unawaited(alerts.start());
  }
  @override
  void dispose() { alerts.dispose(); sync.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => MultiRepositoryProvider(providers: [
    RepositoryProvider<AppDatabase>.value(value: widget.db), RepositoryProvider<ReceiptService>.value(value: receipts), ChangeNotifierProvider<SyncService>.value(value: sync),
  ],child: MultiBlocProvider(providers: [
    BlocProvider(create: (_) => CategoriaCubit(CategoriaRepository(widget.db,userId: widget.userId))..carregar()),
    BlocProvider(create: (_) => CarteiraCubit(CarteiraRepository(widget.db,userId: widget.userId))..carregar()),
    BlocProvider(create: (_) => TransacaoCubit(TransacaoRepository(widget.db,userId: widget.userId))..carregar()),
    BlocProvider(create: (_) => OrcamentoCubit(budgets)..carregar()),
  ],child: HomeScreen(onLogout: widget.client == null ? null : () async { await widget.client!.auth.signOut(scope: SignOutScope.local); })));
}
