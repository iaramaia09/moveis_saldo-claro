import 'dart:async';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../database/app_database.dart';
import '../../repositories/orcamento_repository.dart';

class BudgetAlerts {
  final AppDatabase db;
  final OrcamentoRepository repository;
  final void Function(String) onMessage;
  BudgetAlerts(this.db,this.repository,this.onMessage);
  final plugin = FlutterLocalNotificationsPlugin();
  StreamSubscription<void>? _subscription;
  bool _closed = false, _nativeReady = false;
  Future<void> start() async {
    if (!kIsWeb && (defaultTargetPlatform == TargetPlatform.android || defaultTargetPlatform == TargetPlatform.iOS)) {
      try {
        final ok = await plugin.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('ic_notification'), iOS: DarwinInitializationSettings()));
        _nativeReady = ok != false;
        if (defaultTargetPlatform == TargetPlatform.android) {
          final granted = await plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
          _nativeReady = _nativeReady && granted != false;
        }
      } catch (_) { _nativeReady = false; }
    }
    if (_closed) return;
    _subscription = repository.observarOrcamentos().asyncMap(_check).listen((_) {}, onError: (Object e) { if (!_closed) onMessage('Não foi possível verificar alertas de orçamento.'); });
  }
  Future<void> _check(List<OrcamentoResumo> rows) async {
    for (final r in rows) {
      if (_closed) return;
      if (r.orcamento.mesReferencia != mesDe(DateTime.now())) continue;
      final key = 'alert:${repository.userId}:${r.orcamento.id}';
      final old = await db.customSelect('SELECT value FROM sync_meta WHERE key = ?', variables: [Variable<String>(key)]).getSingleOrNull();
      final previous = int.tryParse(old?.read<String>('value') ?? '0') ?? 0;
      final level = r.percentual >= 100 ? 100 : r.percentual >= 80 ? 80 : 0;
      if (_closed) return;
      if (level > previous) {
        final message = '${r.categoria.nome}: ${r.percentual.toStringAsFixed(0)}% do limite mensal utilizado.';
        onMessage(message);
        if (_nativeReady) {
          try { await plugin.show(id: r.orcamento.id.hashCode & 0x7fffffff, title: 'Alerta de orçamento', body: message, notificationDetails: const NotificationDetails(android: AndroidNotificationDetails('budget_alerts','Alertas de orçamento', channelDescription: 'Limites mensais de gastos', importance: Importance.high, priority: Priority.high), iOS: DarwinNotificationDetails())); } catch (_) { /* aviso visual continua disponível */ }
        }
      }
      if (level != previous) await db.customStatement('INSERT OR REPLACE INTO sync_meta (key,value) VALUES (?,?)',[key,'$level']);
    }
  }
  void dispose() { _closed = true; _subscription?.cancel(); }
}
