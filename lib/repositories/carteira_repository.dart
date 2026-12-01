import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/database/app_database.dart';

class CarteiraResumo {
  final Carteira carteira;
  final int saldoAtual;

  CarteiraResumo(this.carteira, this.saldoAtual);
}

class CarteiraRepository {
  final AppDatabase db;
  final String userId;

  CarteiraRepository(this.db, {required this.userId});

  Stream<List<CarteiraResumo>> observarCarteiras() {
    return db.customSelect(
      '''
      SELECT c.*,
        c.saldo_inicial + COALESCE((
          SELECT SUM(
            CASE
              WHEN cat.tipo = 'receita' THEN t.valor
              ELSE -t.valor
            END
          )
          FROM transacoes t
          JOIN categorias cat ON cat.id = t.categoria_id
          WHERE t.carteira_id = c.id
            AND t.deleted_at IS NULL
            AND cat.deleted_at IS NULL
            AND t.user_id = c.user_id
            AND cat.user_id = c.user_id
        ), 0) AS saldo_atual
      FROM carteiras c
      WHERE c.deleted_at IS NULL
        AND c.user_id = ?
      ORDER BY c.nome
      ''',
      variables: [Variable<String>(userId)],
      readsFrom: {
  db.carteiras,
  db.transacoes,
  db.categorias,
},
    ).watch().map(
      (rows) => rows.map((row) {
        return CarteiraResumo(
          db.carteiras.map(row.data),
          row.read<int>('saldo_atual'),
        );
      }).toList(),
    );
  }

  Future<void> criar({
    required String nome,
    required String tipo,
    required int saldoInicial,
  }) async {
    final agora = DateTime.now().toUtc();

    await db.into(db.carteiras).insert(
      CarteirasCompanion.insert(
        id: const Uuid().v4(),
        userId: userId,
        nome: nome.trim(),
        tipo: tipo,
        saldoInicial: Value(saldoInicial),
        createdAt: agora,
        updatedAt: agora,
      ),
    );
  }

  Future<void> atualizar({
    required Carteira carteira,
    required String nome,
    required String tipo,
    required int saldoInicial,
  }) async {
    await (db.update(db.carteiras)
      ..where((t) =>
        t.id.equals(carteira.id) &
        t.userId.equals(userId) &
        t.deletedAt.isNull()
      )
    ).write(
      CarteirasCompanion(
        nome: Value(nome.trim()),
        tipo: Value(tipo),
        saldoInicial: Value(saldoInicial),
        updatedAt: Value(DateTime.now().toUtc()),
        syncStatus: Value(
          carteira.syncStatus == 'pending_create'
            ? 'pending_create'
            : 'pending_update',
        ),
      ),
    );
  }

  Future<void> excluir(Carteira carteira) async {
    await db.transaction(() async {
      final transacoes = await (
        db.select(db.transacoes)
          ..where((t) =>
            t.carteiraId.equals(carteira.id) &
            t.userId.equals(userId) &
            t.deletedAt.isNull()
          )
      ).get();

      if (transacoes.isNotEmpty) {
        throw Exception(
          'Esta carteira possui transações vinculadas.',
        );
      }

      final agora = DateTime.now().toUtc();

      await (db.update(db.carteiras)
        ..where((t) =>
          t.id.equals(carteira.id) &
          t.userId.equals(userId)
        )
      ).write(
        CarteirasCompanion(
          deletedAt: Value(agora),
          updatedAt: Value(agora),
          syncStatus: const Value('pending_delete'),
        ),
      );
    });
  }
}