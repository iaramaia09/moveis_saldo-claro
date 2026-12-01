import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/database/app_database.dart';

class TransacaoResumo {
  final Transacao transacao;
  final Categoria categoria;
  final Carteira carteira;

  TransacaoResumo(
    this.transacao,
    this.categoria,
    this.carteira,
  );
}

class TransacaoRepository {
  final AppDatabase db;
  final String userId;

  TransacaoRepository(
    this.db, {
    required this.userId,
  });

  Stream<List<TransacaoResumo>> observarTransacoes() {
    final consulta = db.select(db.transacoes).join([
      innerJoin(
        db.categorias,
        db.categorias.id.equalsExp(
          db.transacoes.categoriaId,
        ),
      ),
      innerJoin(
        db.carteiras,
        db.carteiras.id.equalsExp(
          db.transacoes.carteiraId,
        ),
      ),
    ]);

    consulta.where(
      db.transacoes.deletedAt.isNull() &
      db.transacoes.userId.equals(userId) &
      db.categorias.userId.equals(userId) &
      db.carteiras.userId.equals(userId) &
      db.categorias.deletedAt.isNull() & db.carteiras.deletedAt.isNull(),
    );

    consulta.orderBy([
      OrderingTerm.desc(db.transacoes.data),
    ]);

    return consulta.watch().map(
      (linhas) => linhas.map((linha) {
        return TransacaoResumo(
          linha.readTable(db.transacoes),
          linha.readTable(db.categorias),
          linha.readTable(db.carteiras),
        );
      }).toList(),
    );
  }

  Future<List<Categoria>> buscarCategorias() {
    return (db.select(db.categorias)
          ..where((t) =>
              t.deletedAt.isNull() &
              t.userId.equals(userId)))
        .get();
  }

  Future<List<Carteira>> buscarCarteiras() {
    return (db.select(db.carteiras)
          ..where((t) =>
              t.deletedAt.isNull() &
              t.userId.equals(userId)))
        .get();
  }

  Future<void> validar({
    required String categoriaId,
    required String carteiraId,
    required int valor,
    required String descricao,
  }) async {
    if (valor <= 0) {
      throw Exception('Informe um valor positivo.');
    }

    if (descricao.trim().isEmpty) {
      throw Exception('Informe uma descrição.');
    }

    final categorias = await buscarCategorias();
    final carteiras = await buscarCarteiras();

    if (!categorias.any((c) => c.id == categoriaId)) {
      throw Exception('Categoria inválida.');
    }

    if (!carteiras.any((c) => c.id == carteiraId)) {
      throw Exception('Carteira inválida.');
    }
  }

  Future<void> criar({
    required String categoriaId,
    required String carteiraId,
    required int valor,
    required DateTime data,
    required String descricao,
    String? comprovanteUrl,
  }) async {
    await db.transaction(() async {
      await validar(
        categoriaId: categoriaId,
        carteiraId: carteiraId,
        valor: valor,
        descricao: descricao,
      );

      final agora = DateTime.now().toUtc();

      await db.into(db.transacoes).insert(
        TransacoesCompanion.insert(
          id: const Uuid().v4(),
          userId: userId,
          categoriaId: categoriaId,
          carteiraId: carteiraId,
          valor: valor,
          data: data,
          descricao: descricao.trim(),
          comprovanteUrl: Value(comprovanteUrl),
          createdAt: agora,
          updatedAt: agora,
        ),
      );
    });
  }

  Future<void> atualizar({
    required Transacao transacao,
    required String categoriaId,
    required String carteiraId,
    required int valor,
    required DateTime data,
    required String descricao,
    String? comprovanteUrl,
  }) async {
    await db.transaction(() async {
      await validar(
        categoriaId: categoriaId,
        carteiraId: carteiraId,
        valor: valor,
        descricao: descricao,
      );

      await (db.update(db.transacoes)
            ..where((t) =>
                t.id.equals(transacao.id) &
                t.userId.equals(userId) &
                t.deletedAt.isNull()))
          .write(
        TransacoesCompanion(
          categoriaId: Value(categoriaId),
          carteiraId: Value(carteiraId),
          valor: Value(valor),
          data: Value(data),
          descricao: Value(descricao.trim()),
          comprovanteUrl: Value(comprovanteUrl),
          updatedAt: Value(DateTime.now().toUtc()),
          syncStatus: Value(
            transacao.syncStatus == 'pending_create'
                ? 'pending_create'
                : 'pending_update',
          ),
        ),
      );
    });
  }

  Future<void> excluir(Transacao transacao) async {
    final agora = DateTime.now().toUtc();

    await (db.update(db.transacoes)
          ..where((t) =>
              t.id.equals(transacao.id) &
              t.userId.equals(userId) &
              t.deletedAt.isNull()))
        .write(
      TransacoesCompanion(
        deletedAt: Value(agora),
        updatedAt: Value(agora),
        syncStatus: const Value('pending_delete'),
      ),
    );
  }
}