import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/utils/money_utils.dart';
import '../../cubits/carteira/carteira_cubit.dart';
import '../../cubits/carteira/carteira_state.dart';
import '../../cubits/transacao/transacao_cubit.dart';
import '../../cubits/transacao/transacao_state.dart';
import '../../cubits/orcamento/orcamento_cubit.dart';
import '../../cubits/orcamento/orcamento_state.dart';
import '../../repositories/orcamento_repository.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});
  @override
  Widget build(BuildContext context) {
    final cs = context.watch<CarteiraCubit>().state;
    final ts = context.watch<TransacaoCubit>().state;
    final os = context.watch<OrcamentoCubit>().state;
    if (cs is CarteiraError || ts is TransacaoError || os is OrcamentoError) return Center(child: Column(mainAxisSize: MainAxisSize.min, children: [const Text('Não foi possível carregar o resumo.'), OutlinedButton(onPressed: () { context.read<CarteiraCubit>().carregar(); context.read<TransacaoCubit>().carregar(); context.read<OrcamentoCubit>().carregar(); }, child: const Text('Tentar novamente'))]));
    if (cs is CarteiraLoading || cs is CarteiraInitial || ts is TransacaoLoading || ts is TransacaoInitial || os is OrcamentoLoading || os is OrcamentoInitial) return const Center(child: CircularProgressIndicator());
    final saldo = context.read<CarteiraCubit>().carteiras.fold<int>(0,(a,b) => a+b.saldoAtual);
    final transacoes = context.read<TransacaoCubit>().transacoes;
    final mes = mesDe(DateTime.now());
    final mensais = transacoes.where((t) => mesDe(t.transacao.data.toLocal()) == mes);
    final receitas = mensais.where((t) => t.categoria.tipo == 'receita').fold<int>(0,(a,b) => a+b.transacao.valor);
    final despesas = mensais.where((t) => t.categoria.tipo == 'despesa').fold<int>(0,(a,b) => a+b.transacao.valor);
    final porCategoria = <String,int>{};
    for (final t in mensais.where((t) => t.categoria.tipo == 'despesa')) { porCategoria.update(t.categoria.nome,(v) => v+t.transacao.valor,ifAbsent: () => t.transacao.valor); }
    final gastos = porCategoria.entries.toList()..sort((a,b) => b.value.compareTo(a.value));
    final orcamentos = context.read<OrcamentoCubit>().orcamentos.where((o) => o.orcamento.mesReferencia == mes);
    return Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 920), child: ListView(padding: const EdgeInsets.all(20), children: [
      Text('Seu dinheiro, suas escolhas.', style: Theme.of(context).textTheme.titleMedium),
      const SizedBox(height: 16),
      Container(padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: const Color(0xFF194D3B), borderRadius: BorderRadius.circular(20)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Saldo total das carteiras',style: TextStyle(color: Colors.white70)), const SizedBox(height: 8), Text(MoneyUtils.formatar(saldo),style: const TextStyle(color: Colors.white,fontSize: 32,fontWeight: FontWeight.bold)), const SizedBox(height: 20), Wrap(spacing: 32,runSpacing: 12,children: [Text('Receitas do mês\n${MoneyUtils.formatar(receitas)}',style: const TextStyle(color: Colors.white,fontSize: 16)), Text('Despesas do mês\n${MoneyUtils.formatar(despesas)}',style: const TextStyle(color: Colors.white,fontSize: 16))])])),
      const SizedBox(height: 24), Text('Gastos por categoria • $mes',style: Theme.of(context).textTheme.titleLarge),
      if (gastos.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('Nenhuma despesa neste mês.')),
      for (final g in gastos) Card(child: Padding(padding: const EdgeInsets.all(16),child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${g.key} • ${MoneyUtils.formatar(g.value)}'), const SizedBox(height: 8), LinearProgressIndicator(value: despesas == 0 ? 0 : g.value/despesas)]))),
      const SizedBox(height: 24), Text('Orçamentos do mês',style: Theme.of(context).textTheme.titleLarge),
      if (orcamentos.isEmpty) const Text('Defina seus limites na aba Limites.'),
      for (final o in orcamentos) Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start,children: [Text('${o.categoria.nome} • ${o.percentual.toStringAsFixed(0)}%'),const SizedBox(height: 8),LinearProgressIndicator(value: (o.percentual/100).clamp(0.0,1.0).toDouble(),color: o.percentual>=100?Colors.red:o.percentual>=80?Colors.orange:Colors.green),Text('${MoneyUtils.formatar(o.consumido)} de ${MoneyUtils.formatar(o.orcamento.valorLimite)}')]))),
      const SizedBox(height: 24), Text('Últimas movimentações',style: Theme.of(context).textTheme.titleLarge),
      if (transacoes.isEmpty) const Text('Registre receitas e despesas na aba Extrato.'),
      for (final t in transacoes.take(5)) Card(child: ListTile(leading: Icon(t.categoria.tipo == 'receita' ? Icons.arrow_downward : Icons.arrow_upward,color: t.categoria.tipo == 'receita'?Colors.green:Colors.red), title: Text(t.transacao.descricao), subtitle: Text('${t.categoria.nome} • ${t.carteira.nome}'), trailing: Text('${t.categoria.tipo == 'receita' ? '+' : '-'} ${MoneyUtils.formatar(t.transacao.valor)}'))),
    ])));
  }
}
