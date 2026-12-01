import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

// Campos compartilhados por todas as tabelas.
abstract class BaseTable extends Table {
  TextColumn get id => text()();
  TextColumn get userId => text()();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  TextColumn get syncStatus =>
      text().withDefault(const Constant('pending_create'))();

  @override
  Set<Column> get primaryKey => {id};
}

// Tabela de categorias.
@DataClassName('Categoria')
class Categorias extends BaseTable {
  TextColumn get nome => text().withLength(min: 1, max: 100)();
  TextColumn get tipo => text()();
  TextColumn get cor => text()();
  TextColumn get icone => text()();
}

// Tabela de carteiras.
@DataClassName('Carteira')
class Carteiras extends BaseTable {
  TextColumn get nome => text().withLength(min: 1, max: 100)();
  TextColumn get tipo => text()();

  IntColumn get saldoInicial =>
      integer().withDefault(const Constant(0))();
}

// Tabela de transações.
@DataClassName('Transacao')
class Transacoes extends BaseTable {
  TextColumn get categoriaId =>
      text().references(Categorias, #id)();

  TextColumn get carteiraId =>
      text().references(Carteiras, #id)();

  IntColumn get valor => integer()();
  DateTimeColumn get data => dateTime()();
  TextColumn get descricao => text()();

  TextColumn get comprovanteUrl => text().nullable()();
}

// Tabela de orçamentos.
@DataClassName('Orcamento')
class Orcamentos extends BaseTable {
  TextColumn get categoriaId =>
      text().references(Categorias, #id)();

  IntColumn get valorLimite => integer()();
  TextColumn get mesReferencia => text()();
}

// Configuração do banco de dados.
@DriftDatabase(
  tables: [
    Categorias,
    Carteiras,
    Transacoes,
    Orcamentos,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase()
      : super(
          driftDatabase(
            name: 'saldo_claro_db',
            web: DriftWebOptions(
              sqlite3Wasm: Uri.parse('sqlite3.wasm'),
              driftWorker: Uri.parse('drift_worker.dart.js'),
            ),
          ),
        );

  AppDatabase.forTesting(super.executor);

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();

          await customStatement(
            'CREATE UNIQUE INDEX orcamento_ativo_unico '
            'ON orcamentos (categoria_id, mes_referencia) '
            'WHERE deleted_at IS NULL',
          );
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
          // Tabelas auxiliares locais, sem alterar as quatro entidades Drift.
          await customStatement('CREATE TABLE IF NOT EXISTS sync_meta (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
          await customStatement('CREATE TABLE IF NOT EXISTS receipt_cache (user_id TEXT NOT NULL, path TEXT NOT NULL, data TEXT NOT NULL, PRIMARY KEY (user_id, path))');
        },
      );
}