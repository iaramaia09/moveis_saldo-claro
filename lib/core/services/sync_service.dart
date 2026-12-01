import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart' hide TableUpdate;
import 'package:uuid/uuid.dart';
import '../database/app_database.dart';
import 'receipt_service.dart';

// O servidor controla o cursor de alterações (changed_at), enquanto updated_at
// determina o vencedor do conflito. Nunca há gravação remota a partir da UI.
class SyncService extends ChangeNotifier {
  final AppDatabase db;
  final String userId;
  final SupabaseClient? client;
  final ReceiptService receipts;
  SyncService(this.db, this.userId, this.client, this.receipts);
  static const tables = ['categorias', 'carteiras', 'transacoes', 'orcamentos'];
  static const dates = {'created_at', 'updated_at', 'deleted_at', 'data'};
  static const fields = <String, List<String>>{
    'categorias': ['nome','tipo','cor','icone'],
    'carteiras': ['nome','tipo','saldo_inicial'],
    'transacoes': ['categoria_id','carteira_id','valor','data','descricao','comprovante_url'],
    'orcamentos': ['categoria_id','valor_limite','mes_referencia'],
  };
  static const common = ['id','user_id','created_at','updated_at','deleted_at','sync_status'];
  List<String> columns(String table) => [...common, ...fields[table]!];
  bool busy = false, _disposed = false;
  int pending = 0;
  String? error;
  DateTime? lastSync;
  Timer? _timer, _debounce;
  StreamSubscription<dynamic>? _connection, _changes;
  bool get enabled => client != null;
  Set<ResultSetImplementation<dynamic, dynamic>> get _reads => {db.categorias, db.carteiras, db.transacoes, db.orcamentos};
  void _notify() { if (!_disposed) notifyListeners(); }
  void start() {
    _changes = db.customSelect('SELECT ${tables.map((t) => "(SELECT COUNT(*) FROM $t WHERE user_id = ? AND sync_status <> 'synced')").join(' + ')} AS total', variables: [for (final _ in tables) Variable<String>(userId)], readsFrom: _reads).watch().listen((rows) {
      pending = rows.single.read<int>('total'); _notify();
      if (enabled && pending > 0 && !busy) { _debounce?.cancel(); _debounce = Timer(const Duration(seconds: 2), () => sync()); }
    }, onError: (Object e) { error = '$e'; _notify(); });
    if (enabled) {
      _connection = Connectivity().onConnectivityChanged.listen((_) => sync(), onError: (Object _) {});
      _timer = Timer.periodic(const Duration(seconds: 30), (_) => sync());
      unawaited(sync());
    }
  }
  Future<String?> _meta(String key) async {
    final row = await db.customSelect('SELECT value FROM sync_meta WHERE key = ?', variables: [Variable<String>(key)]).getSingleOrNull();
    return row?.read<String>('value');
  }
  Future<void> _saveMeta(String key, String value) => db.customStatement('INSERT OR REPLACE INTO sync_meta (key,value) VALUES (?,?)', [key,value]);
  Future<List<Map<String,dynamic>>> _pending(String table, bool deleted) async => (await db.customSelect('SELECT * FROM $table WHERE user_id = ? AND sync_status <> ? AND deleted_at IS ${deleted ? 'NOT ' : ''}NULL ORDER BY updated_at, id', variables: [Variable<String>(userId), Variable<String>('synced')]).get()).map((r) => Map<String,dynamic>.from(r.data)).toList();
  Future<Map<String,dynamic>?> _local(String table, String id) async => (await db.customSelect('SELECT * FROM $table WHERE id = ? AND user_id = ?', variables: [Variable<String>(id), Variable<String>(userId)]).getSingleOrNull())?.data;
  Map<String,dynamic> _toRemote(String table, Map<String,dynamic> row) => {for (final c in columns(table)) if (c != 'sync_status') c: dates.contains(c) && row[c] != null ? DateTime.fromMillisecondsSinceEpoch((row[c] as int)*1000, isUtc: true).toIso8601String() : row[c]};
  Map<String,dynamic> _fromRemote(String table, Map<String,dynamic> row) => {for (final c in columns(table)) c: c == 'sync_status' ? 'synced' : dates.contains(c) && row[c] != null ? DateTime.parse(row[c] as String).millisecondsSinceEpoch ~/ 1000 : row[c]};
  bool _same(Map<String,dynamic>? a, Map<String,dynamic> b) => a != null && mapEquals(a,b);
  Future<void> _checkDeletion(String table, Map<String,dynamic> row) async {
    if (row['deleted_at'] == null || !['categorias','carteiras'].contains(table)) return;
    final fk = table == 'categorias' ? 'categoria_id' : 'carteira_id';
    final linked = await db.customSelect('SELECT COUNT(*) AS n FROM transacoes WHERE user_id = ? AND $fk = ? AND deleted_at IS NULL', variables: [Variable<String>(userId), Variable<String>(row['id'] as String)]).getSingle();
    if (linked.read<int>('n') > 0) throw Exception('Conflito: exclusão remota com transações locais vinculadas. Resolva as transações antes de sincronizar.');
  }
  Future<void> _write(String table, Map<String,dynamic> row) async {
    if (row['user_id'] != userId) throw StateError('Registro de outro usuário.');
    await _checkDeletion(table,row);
    final cols = columns(table);
    await db.customStatement('INSERT INTO $table (${cols.join(',')}) VALUES (${List.filled(cols.length,'?').join(',')}) ON CONFLICT(id) DO UPDATE SET ${cols.where((c) => c != 'id').map((c) => '$c=excluded.$c').join(',')} WHERE $table.user_id=excluded.user_id', [for (final c in cols) row[c]]);
  }
  void _invalidate() => db.notifyUpdates({for (final t in db.allTables) TableUpdate.onTable(t)});
  Future<void> _push(String table, bool deleted) async {
    for (final snapshot in await _pending(table,deleted)) {
      if (_disposed) return;
      final id = snapshot['id'] as String;
      final payload = _toRemote(table,snapshot);
      final value = payload['comprovante_url'];
      if (table == 'transacoes' && value is String && ReceiptService.isLocal(value)) {
        if (deleted) { payload['comprovante_url'] = null; }
        else {
          // O cache mantém o arquivo disponível offline depois do upload.
          final path = '$userId/$id/${const Uuid().v4()}';
          await client!.storage.from('comprovantes').uploadBinary(path, ReceiptService.bytes(value), fileOptions: FileOptions(contentType: ReceiptService.mime(value), upsert: false));
          await receipts.cache(path,value);
          payload['comprovante_url'] = path;
        }
      }
      final result = await client!.rpc('saldo_sync_apply', params: {'p_table': table, 'p_row': payload});
      if (_disposed) return;
      await db.transaction(() async {
        final current = await _local(table,id);
        // Uma edição feita enquanto o request estava em trânsito não é perdida.
        if (!_same(current,snapshot)) return;
        if (result == null) {
          await db.customStatement('UPDATE $table SET sync_status = ? WHERE id = ? AND user_id = ?', ['synced',id,userId]);
        } else { await _write(table,_fromRemote(table,Map<String,dynamic>.from(result as Map))); }
      });
      _invalidate();
    }
  }
  Future<void> _pull() async {
    final key = 'sync_cursor:$userId';
    final cursor = await _meta(key);
    final result = Map<String,dynamic>.from(await client!.rpc('saldo_sync_pull', params: {'p_since': cursor}) as Map);
    if (_disposed) return;
    final remoteRows = <String,List<Map<String,dynamic>>>{for (final t in tables) t: (result[t] as List).map((r) => _fromRemote(t, Map<String,dynamic>.from(r as Map))).toList()};
    await db.transaction(() async {
      // Primeiro exclusões de filhos, depois pais ativos, filhos ativos e pais excluídos.
      final order = <(String,bool)>[('transacoes',true),('orcamentos',true),('categorias',false),('carteiras',false),('transacoes',false),('orcamentos',false),('categorias',true),('carteiras',true)];
      // Tombstones de filhos desconhecidos só podem ser importados após seus pais.
      final deferred = <(String,Map<String,dynamic>)>[];
      for (final (table,deleted) in order) {
        for (final row in remoteRows[table]!.where((r) => (r['deleted_at'] != null) == deleted)) {
          final current = await _local(table,row['id'] as String);
          if (current != null && current['sync_status'] != 'synced' && (current['updated_at'] as int) >= (row['updated_at'] as int)) continue;
          if (deleted && current == null && (table == 'transacoes' || table == 'orcamentos')) { deferred.add((table,row)); continue; }
          await _write(table,row);
        }
      }
      for (final (table,row) in deferred) { await _write(table,row); }
      await _saveMeta(key,result['cursor'] as String);
    });
    _invalidate();
  }
  Future<void> sync() async {
    if (!enabled || busy || _disposed) return;
    _debounce?.cancel();
    if (client!.auth.currentUser?.id != userId) return;
    busy = true; error = null; _notify();
    try {
      // Pais antes de filhos nas inclusões; ordem inversa nas exclusões.
      for (final t in ['categorias','carteiras']) { await _push(t,false); if (_disposed) return; }
      // Uma exclusão de orçamento precisa chegar antes de sua recriação no mesmo mês.
      for (final t in ['orcamentos','transacoes']) { await _push(t,true); if (_disposed) return; }
      for (final t in ['transacoes','orcamentos']) { await _push(t,false); if (_disposed) return; }
      for (final t in ['carteiras','categorias']) { await _push(t,true); if (_disposed) return; }
      await _pull();
      lastSync = DateTime.now();
    } catch (e) { error = '$e'; }
    finally { busy = false; _notify(); }
  }
  @override
  void dispose() { _disposed = true; _timer?.cancel(); _debounce?.cancel(); _connection?.cancel(); _changes?.cancel(); super.dispose(); }
}
