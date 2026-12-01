import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../core/database/app_database.dart';

class CategoriaRepository {
  final AppDatabase db;
  final String userId;

  CategoriaRepository(this.db, {required this.userId});

  // READ: observar as categorias salvas.
  Stream<List<Categoria>> observarCategorias() {
    return (db.select(db.categorias)
          ..where(
            (t) =>
                t.deletedAt.isNull() &
                t.userId.equals(userId),
          )
          ..orderBy([
            (t) => OrderingTerm.asc(t.tipo),
            (t) => OrderingTerm.asc(t.nome),
          ]))
        .watch();
  }

  // CREATE: cadastrar uma categoria.
  Future<void> criar({
    required String nome,
    required String tipo,
    required String cor,
    required String icone,
  }) async {
    final agora = DateTime.now().toUtc();

    await db.into(db.categorias).insert(
          CategoriasCompanion.insert(
            id: const Uuid().v4(),
            userId: userId,
            nome: nome.trim(),
            tipo: tipo,
            cor: cor,
            icone: icone,
            createdAt: agora,
            updatedAt: agora,
          ),
        );
  }

  // UPDATE: atualizar uma categoria.
  Future<void> atualizar({
    required Categoria categoria,
    required String nome,
    required String cor,
    required String icone,
  }) async {
    await (db.update(db.categorias)
          ..where(
            (t) =>
                t.id.equals(categoria.id) &
                t.userId.equals(userId) &
                t.deletedAt.isNull(),
          ))
        .write(
      CategoriasCompanion(
        nome: Value(nome.trim()),
        cor: Value(cor),
        icone: Value(icone),
        updatedAt: Value(DateTime.now().toUtc()),
        syncStatus: Value(
          categoria.syncStatus == 'pending_create'
              ? 'pending_create'
              : 'pending_update',
        ),
      ),
    );
  }

  // DELETE: realizar exclusão lógica.
  Future<void> excluir(Categoria categoria) async {
    await db.transaction(() async {
      final transacoes = await (
        db.select(db.transacoes)
          ..where(
            (t) =>
                t.categoriaId.equals(categoria.id) &
                t.userId.equals(userId) &
                t.deletedAt.isNull(),
          )
      ).get();

      if (transacoes.isNotEmpty) {
        throw Exception(
          'Não é possível excluir uma categoria '
          'que possui transações vinculadas.',
        );
      }

      final agora = DateTime.now().toUtc();

      // Excluir os orçamentos vinculados.
      await (db.update(db.orcamentos)
            ..where(
              (t) =>
                  t.categoriaId.equals(categoria.id) &
                  t.userId.equals(userId) &
                  t.deletedAt.isNull(),
            ))
          .write(
        OrcamentosCompanion(
          deletedAt: Value(agora),
          updatedAt: Value(agora),
          syncStatus: const Value('pending_delete'),
        ),
      );

      // Excluir a categoria.
      await (db.update(db.categorias)
            ..where(
              (t) =>
                  t.id.equals(categoria.id) &
                  t.userId.equals(userId),
            ))
          .write(
        CategoriasCompanion(
          deletedAt: Value(agora),
          updatedAt: Value(agora),
          syncStatus: const Value('pending_delete'),
        ),
      );
    });
  }
}