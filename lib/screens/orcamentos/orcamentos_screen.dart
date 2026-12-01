import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../core/utils/money_utils.dart';
import '../../cubits/orcamento/orcamento_cubit.dart';
import '../../cubits/orcamento/orcamento_state.dart';
import '../../repositories/orcamento_repository.dart';
import 'orcamento_form.dart';

class OrcamentosScreen extends StatefulWidget {
  const OrcamentosScreen({super.key});
  @override
  State<OrcamentosScreen> createState() => _OrcamentosScreenState();
}
class _OrcamentosScreenState extends State<OrcamentosScreen> {
  String? mes;
  Future<void> formulario([OrcamentoResumo? resumo]) async {
    final cubit = context.read<OrcamentoCubit>();
    try {
      final categorias = await cubit.repository.buscarCategorias();
      if (!mounted) return;
      if (categorias.isEmpty) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Cadastre uma categoria de despesa primeiro.'))); return; }
      final r = await showDialog<Map<String, dynamic>>(context: context, builder: (_) => OrcamentoForm(categorias: categorias, orcamento: resumo?.orcamento));
      if (r == null || cubit.isClosed) return;
      if (resumo == null) {
        await cubit.criar(categoriaId: r['categoria'] as String, valorLimite: r['limite'] as int, mesReferencia: r['mes'] as String);
      } else { await cubit.atualizar(resumo.orcamento, r['limite'] as int); }
    } catch (e) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e'))); }
  }
  Future<void> excluir(OrcamentoResumo r) async {
    final cubit = context.read<OrcamentoCubit>();
    final ok = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Excluir orçamento?'), content: Text(r.categoria.nome), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Excluir'))]));
    if (ok == true && !cubit.isClosed) await cubit.excluir(r.orcamento);
  }
  @override
  Widget build(BuildContext context) => BlocConsumer<OrcamentoCubit, OrcamentoState>(
    listener: (context, state) { if (state is OrcamentoSuccess) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.mensagem))); if (state is OrcamentoError) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(state.mensagem))); },
    builder: (context, state) {
      final cubit = context.read<OrcamentoCubit>();
      final ocupado = state is OrcamentoLoading || state is OrcamentoInitial;
      final todos = cubit.orcamentos;
      final meses = todos.map((r) => r.orcamento.mesReferencia).toSet().toList()..sort((a,b) => b.compareTo(a));
      return Scaffold(
        floatingActionButton: ocupado ? null : FloatingActionButton.extended(onPressed: () => formulario(), icon: const Icon(Icons.add), label: const Text('Novo orçamento')),
        body: ocupado ? const Center(child: CircularProgressIndicator()) : state is OrcamentoError ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text(state.mensagem), OutlinedButton(onPressed: cubit.carregar, child: const Text('Tentar novamente'))]))) : state is OrcamentoEmpty ? const Center(child: Text('Nenhum orçamento. Crie seu primeiro limite mensal.')) : ListView(padding: const EdgeInsets.fromLTRB(16,16,16,96), children: [
          DropdownButton<String>(value: meses.contains(mes) ? mes : null, isExpanded: true, hint: const Text('Todos os meses'), items: [const DropdownMenuItem<String>(value: null, child: Text('Todos os meses')), for (final m in meses) DropdownMenuItem(value: m, child: Text(m))], onChanged: (v) => setState(() => mes = v)),
          for (final r in todos.where((r) => mes == null || !meses.contains(mes) || r.orcamento.mesReferencia == mes)) Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [Expanded(child: Text('${r.categoria.nome} • ${r.orcamento.mesReferencia}', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17))), PopupMenuButton<String>(onSelected: (v) { if (v == 'editar') {
              formulario(r);
            } else {
              excluir(r);
            } }, itemBuilder: (_) => const [PopupMenuItem(value: 'editar', child: Text('Editar limite')), PopupMenuItem(value: 'excluir', child: Text('Excluir'))])]),
            LinearProgressIndicator(value: (r.percentual / 100).clamp(0.0, 1.0).toDouble(), color: r.percentual >= 100 ? Colors.red : r.percentual >= 80 ? Colors.orange : Colors.green),
            const SizedBox(height: 8), Text('${MoneyUtils.formatar(r.consumido)} de ${MoneyUtils.formatar(r.orcamento.valorLimite)} • ${r.percentual.toStringAsFixed(0)}%'),
            Text(r.consumido > r.orcamento.valorLimite ? 'Excedido: ${MoneyUtils.formatar(r.consumido - r.orcamento.valorLimite)}' : 'Disponível: ${MoneyUtils.formatar(r.orcamento.valorLimite - r.consumido)}'),
          ])))
        ]),
      );
    });
}
