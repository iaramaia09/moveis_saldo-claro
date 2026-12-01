import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import '../core/database/app_database.dart';

class OrcamentoResumo {
  final Orcamento orcamento;
  final Categoria categoria;
  final int consumido;
  const OrcamentoResumo(this.orcamento, this.categoria, this.consumido);
  double get percentual => consumido / orcamento.valorLimite * 100;
}

String mesDe(DateTime data) => '${data.year.toString().padLeft(4, '0')}-${data.month.toString().padLeft(2, '0')}';

class OrcamentoRepository {
  final AppDatabase db;
  final String userId;
  OrcamentoRepository(this.db, {required this.userId});

  Stream<List<OrcamentoResumo>> observarOrcamentos() {
    final o = db.orcamentos;
    final c = db.categorias;
    final t = db.transacoes;
    final consulta = db.select(o).join([
      innerJoin(c, c.id.equalsExp(o.categoriaId) & c.userId.equalsExp(o.userId)),
      leftOuterJoin(t, t.categoriaId.equalsExp(o.categoriaId) & t.userId.equalsExp(o.userId) & t.deletedAt.isNull()),
    ]);
    consulta.where(o.userId.equals(userId) & o.deletedAt.isNull() & c.deletedAt.isNull() & c.tipo.equals('despesa'));
    consulta.orderBy([OrderingTerm.desc(o.mesReferencia), OrderingTerm.asc(c.nome)]);
    return consulta.watch().map((rows) {
      final resumos = <String, OrcamentoResumo>{};
      for (final row in rows) {
        final budget = row.readTable(o);
        final categoria = row.readTable(c);
        final tx = row.readTableOrNull(t);
        final valor = tx != null && mesDe(tx.data.toLocal()) == budget.mesReferencia ? tx.valor : 0;
        final acumulado = resumos[budget.id]?.consumido ?? 0;
        resumos[budget.id] = OrcamentoResumo(budget, categoria, acumulado + valor);
      }
      return resumos.values.toList();
    });
  }

  Future<List<Categoria>> buscarCategorias() => (db.select(db.categorias)
    ..where((t) => t.userId.equals(userId) & t.deletedAt.isNull() & t.tipo.equals('despesa'))
    ..orderBy([(t) => OrderingTerm.asc(t.nome)])).get();

  Future<void> criar({required String categoriaId, required int valorLimite, required String mesReferencia}) async {
    if (valorLimite <= 0) throw Exception('Informe um limite positivo.');
    if (!RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(mesReferencia)) throw Exception('Mês inválido.');
    await db.transaction(() async {
      if (!(await buscarCategorias()).any((c) => c.id == categoriaId)) throw Exception('Selecione uma categoria de despesa.');
      final existente = await (db.select(db.orcamentos)..where((t) => t.userId.equals(userId) & t.categoriaId.equals(categoriaId) & t.mesReferencia.equals(mesReferencia) & t.deletedAt.isNull())).getSingleOrNull();
      if (existente != null) throw Exception('Já existe um orçamento para esta categoria neste mês.');
      final agora = DateTime.now().toUtc();
      await db.into(db.orcamentos).insert(OrcamentosCompanion.insert(id: const Uuid().v4(), userId: userId, categoriaId: categoriaId, valorLimite: valorLimite, mesReferencia: mesReferencia, createdAt: agora, updatedAt: agora));
    });
  }

  Future<void> atualizar(Orcamento o, int limite) async {
    if (limite <= 0) throw Exception('Informe um limite positivo.');
    await (db.update(db.orcamentos)..where((t) => t.id.equals(o.id) & t.userId.equals(userId) & t.deletedAt.isNull())).write(OrcamentosCompanion(valorLimite: Value(limite), updatedAt: Value(DateTime.now().toUtc()), syncStatus: Value(o.syncStatus == 'pending_create' ? 'pending_create' : 'pending_update')));
  }

  Future<void> excluir(Orcamento o) async {
    final agora = DateTime.now().toUtc();
    await (db.update(db.orcamentos)..where((t) => t.id.equals(o.id) & t.userId.equals(userId) & t.deletedAt.isNull())).write(OrcamentosCompanion(deletedAt: Value(agora), updatedAt: Value(agora), syncStatus: const Value('pending_delete')));
  }
}
