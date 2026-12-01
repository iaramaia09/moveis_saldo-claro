import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saldo_claro/core/database/app_database.dart';
import 'package:saldo_claro/core/utils/money_utils.dart';
import 'package:saldo_claro/repositories/categoria_repository.dart';
import 'package:saldo_claro/repositories/carteira_repository.dart';
import 'package:saldo_claro/repositories/transacao_repository.dart';
import 'package:saldo_claro/repositories/orcamento_repository.dart';

void main() {
  test('valores em centavos', () {
    expect(MoneyUtils.paraCentavos('25,50'), 2550);
    expect(MoneyUtils.paraCentavos('0,01'), 1);
    expect(MoneyUtils.paraCentavos('abc'), isNull);
  });
  test('CRUDs, saldo, consumo, restrições e isolamento', () async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    const uid = 'teste';
    final categorias = CategoriaRepository(db,userId: uid);
    final carteiras = CarteiraRepository(db,userId: uid);
    final transacoes = TransacaoRepository(db,userId: uid);
    final orcamentos = OrcamentoRepository(db,userId: uid);
    await categorias.criar(nome: 'Mercado',tipo: 'despesa',cor: 'FF398367',icone: 'compras');
    await carteiras.criar(nome: 'Conta',tipo: 'conta_corrente',saldoInicial: 100000);
    final cat = (await categorias.observarCategorias().first).single;
    final cart = (await carteiras.observarCarteiras().first).single.carteira;
    final now = DateTime.now();
    final mes = mesDe(now);
    await orcamentos.criar(categoriaId: cat.id,valorLimite: 50000,mesReferencia: mes);
    await expectLater(orcamentos.criar(categoriaId: cat.id,valorLimite: 50000,mesReferencia: mes),throwsException);
    await transacoes.criar(categoriaId: cat.id,carteiraId: cart.id,valor: 40000,data: now,descricao: 'Compra');
    expect((await carteiras.observarCarteiras().first).single.saldoAtual,60000);
    expect((await orcamentos.observarOrcamentos().first).single.percentual,80);
    await expectLater(categorias.excluir(cat),throwsException);
    await expectLater(carteiras.excluir(cart),throwsException);
    final tx = (await transacoes.observarTransacoes().first).single.transacao;
    await transacoes.atualizar(transacao: tx,categoriaId: cat.id,carteiraId: cart.id,valor: 50000,data: now,descricao: 'Compra editada');
    expect((await orcamentos.observarOrcamentos().first).single.percentual,100);
    final updated = (await transacoes.observarTransacoes().first).single.transacao;
    await transacoes.excluir(updated);
    expect((await carteiras.observarCarteiras().first).single.saldoAtual,100000);
    expect((await orcamentos.observarOrcamentos().first).single.consumido,0);
    await categorias.excluir(cat);
    expect(await orcamentos.observarOrcamentos().first,isEmpty);
    await carteiras.excluir(cart);
    expect(await carteiras.observarCarteiras().first,isEmpty);
    expect(await CategoriaRepository(db,userId:'outro').observarCategorias().first,isEmpty);
  });
}
