import 'dart:typed_data';
import '../../core/services/receipt_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../core/utils/money_utils.dart';

import '../../cubits/transacao/transacao_cubit.dart';
import '../../cubits/transacao/transacao_state.dart';

import '../../repositories/transacao_repository.dart';

import 'transacao_form.dart';

class TransacoesScreen extends StatefulWidget {
  const TransacoesScreen({super.key});

  @override
  State<TransacoesScreen> createState() =>
      _TransacoesScreenState();
}

class _TransacoesScreenState
    extends State<TransacoesScreen> {
  String filtro = 'todas';
  String? categoriaFiltro, carteiraFiltro;
  DateTimeRange? periodo;

  Future<void> selecionarPeriodo() async {
    final resultado = await showDateRangePicker(context: context, firstDate: DateTime(1900), lastDate: DateTime(2100), initialDateRange: periodo);
    if (mounted && resultado != null) setState(() => periodo = resultado);
  }

  Future<void> verComprovante(String valor) async {
    final service = context.read<ReceiptService>();
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(title: const Text('Comprovante'), content: SizedBox(width: 420, child: FutureBuilder<Uint8List>(future: service.carregar(valor), builder: (_, s) { if (s.hasError) return Text('Não foi possível abrir: ${s.error}'); if (!s.hasData) return const Center(child: CircularProgressIndicator()); return InteractiveViewer(child: Image.memory(s.data!, fit: BoxFit.contain)); })), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Fechar'))]));
  }

  Future<void> abrirFormulario({
    TransacaoResumo? resumo,
  }) async {
    final cubit = context.read<TransacaoCubit>();

    try {
      final categorias =
          await cubit.repository.buscarCategorias();

      final carteiras =
          await cubit.repository.buscarCarteiras();

      if (!mounted) return;

      if (categorias.isEmpty || carteiras.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Cadastre pelo menos uma categoria '
              'e uma carteira primeiro.',
            ),
          ),
        );

        return;
      }

      final resultado =
          await showDialog<Map<String, dynamic>>(
        context: context,
        builder: (_) => TransacaoForm(
          categorias: categorias,
          carteiras: carteiras,
          resumo: resumo,
          recibos: context.read<ReceiptService>(),
        ),
      );

      if (resultado == null || cubit.isClosed) return;

      if (resumo == null) {
        await cubit.criar(
          categoriaId: resultado['categoriaId'] as String,
          carteiraId: resultado['carteiraId'] as String,
          valor: resultado['valor'] as int,
          data: resultado['data'] as DateTime,
          descricao: resultado['descricao'] as String,
          comprovanteUrl: resultado['comprovanteUrl'] as String?,
        );
      } else {
        await cubit.atualizar(
          transacao: resumo.transacao,
          categoriaId: resultado['categoriaId'] as String,
          carteiraId: resultado['carteiraId'] as String,
          valor: resultado['valor'] as int,
          data: resultado['data'] as DateTime,
          descricao: resultado['descricao'] as String,
          comprovanteUrl: resultado['comprovanteUrl'] as String?,
        );
      }
    } catch (erro) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(erro.toString())),
      );
    }
  }

  Future<void> confirmarExclusao(
    TransacaoResumo resumo,
  ) async {
    final cubit = context.read<TransacaoCubit>();

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir transação?'),
        content: Text(
          'Deseja excluir '
          '"${resumo.transacao.descricao}"?',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmado == true && !cubit.isClosed) {
      await cubit.excluir(resumo.transacao);
    }
  }

  Widget construirLista(
    List<TransacaoResumo> transacoes,
  ) {
    final categorias = {for (final t in transacoes) t.categoria.id: t.categoria.nome};
    final carteiras = {for (final t in transacoes) t.carteira.id: t.carteira.nome};
    final base = transacoes.where((t) {
      final data = t.transacao.data.toLocal();
      final dia = DateTime(data.year, data.month, data.day);
      return (categoriaFiltro == null || !categorias.containsKey(categoriaFiltro) || t.categoria.id == categoriaFiltro) &&
        (carteiraFiltro == null || !carteiras.containsKey(carteiraFiltro) || t.carteira.id == carteiraFiltro) &&
        (periodo == null || (!dia.isBefore(periodo!.start) && !dia.isAfter(periodo!.end)));
    }).toList();
    final receitas = base.where((t) => t.categoria.tipo == 'receita').fold<int>(0, (a,t) => a + t.transacao.valor);
    final despesas = base.where((t) => t.categoria.tipo == 'despesa').fold<int>(0, (a,t) => a + t.transacao.valor);
    final filtradas = base.where((t) => filtro == 'todas' || t.categoria.tipo == filtro).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: resumoFinanceiro(
                'Receitas',
                receitas,
                Colors.green.shade700,
                Icons.arrow_downward,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: resumoFinanceiro(
                'Despesas',
                despesas,
                Colors.red.shade700,
                Icons.arrow_upward,
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Todas'),
              selected: filtro == 'todas',
              onSelected: (_) {
                setState(() => filtro = 'todas');
              },
            ),
            ChoiceChip(
              label: const Text('Receitas'),
              selected: filtro == 'receita',
              onSelected: (_) {
                setState(() => filtro = 'receita');
              },
            ),
            ChoiceChip(
              label: const Text('Despesas'),
              selected: filtro == 'despesa',
              onSelected: (_) {
                setState(() => filtro = 'despesa');
              },
            ),
          ],
        ),

        const SizedBox(height: 20),

        Wrap(spacing: 12, runSpacing: 8, children: [
          SizedBox(width: 230, child: DropdownButton<String>(isExpanded: true, value: categorias.containsKey(categoriaFiltro) ? categoriaFiltro : null, hint: const Text('Todas as categorias'), items: [const DropdownMenuItem<String>(value: null, child: Text('Todas as categorias')), for (final c in categorias.entries) DropdownMenuItem(value: c.key, child: Text(c.value, overflow: TextOverflow.ellipsis))], onChanged: (v) => setState(() => categoriaFiltro = v))),
          SizedBox(width: 230, child: DropdownButton<String>(isExpanded: true, value: carteiras.containsKey(carteiraFiltro) ? carteiraFiltro : null, hint: const Text('Todas as carteiras'), items: [const DropdownMenuItem<String>(value: null, child: Text('Todas as carteiras')), for (final c in carteiras.entries) DropdownMenuItem(value: c.key, child: Text(c.value, overflow: TextOverflow.ellipsis))], onChanged: (v) => setState(() => carteiraFiltro = v))),
          OutlinedButton.icon(onPressed: selecionarPeriodo, icon: const Icon(Icons.date_range), label: Text(periodo == null ? 'Selecionar período' : '${DateFormat('dd/MM/yy').format(periodo!.start)} – ${DateFormat('dd/MM/yy').format(periodo!.end)}')),
          TextButton(onPressed: () => setState(() { filtro = 'todas'; categoriaFiltro = null; carteiraFiltro = null; periodo = null; }), child: const Text('Limpar filtros')),
        ]),
        const SizedBox(height: 12),
        if (filtradas.isEmpty)
          const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('Nenhuma transação encontrada.'),
            ),
          ),

        ...filtradas.map(construirItem),

        const SizedBox(height: 80),
      ],
    );
  }

  Widget resumoFinanceiro(
    String titulo,
    int valor,
    Color cor,
    IconData icone,
  ) {
    return Card(
      elevation: 0,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icone, color: cor),
            const SizedBox(height: 8),
            Text(titulo),
            const SizedBox(height: 8),
            Text(
              MoneyUtils.formatar(valor),
              style: TextStyle(
                color: cor,
                fontSize: 20,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget construirItem(TransacaoResumo resumo) {
    final transacao = resumo.transacao;

    final receita = resumo.categoria.tipo == 'receita';

    final cor = receita
        ? Colors.green.shade700
        : Colors.red.shade700;

    return Card(
      elevation: 0,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: cor.withValues(alpha: 0.12),
          child: Icon(
            receita
                ? Icons.arrow_downward
                : Icons.arrow_upward,
            color: cor,
          ),
        ),
        title: Text(transacao.descricao),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${resumo.categoria.nome} • '
              '${resumo.carteira.nome}',
            ),
            Text(
              DateFormat('dd/MM/yyyy')
                  .format(transacao.data.toLocal()),
            ),
            const SizedBox(height: 4),
            Text(
              '${receita ? '+' : '-'} '
              '${MoneyUtils.formatar(transacao.valor)}',
              style: TextStyle(
                color: cor,
                fontWeight: FontWeight.bold,
                fontSize: 16,
              ),
            ),
          ],
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (acao) {
            if (acao == 'editar') {
              abrirFormulario(resumo: resumo);
            }

            if (acao == 'comprovante' && transacao.comprovanteUrl != null) verComprovante(transacao.comprovanteUrl!);
            if (acao == 'excluir') {
              confirmarExclusao(resumo);
            }
          },
          itemBuilder: (_) => [
            if (transacao.comprovanteUrl != null) const PopupMenuItem(value: 'comprovante', child: Text('Ver comprovante')),
            PopupMenuItem(
              value: 'editar',
              child: Text('Editar'),
            ),
            PopupMenuItem(
              value: 'excluir',
              child: Text('Excluir'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<TransacaoCubit, TransacaoState>(
      listener: (context, state) {
        if (state is TransacaoSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.mensagem)),
          );
        }

        if (state is TransacaoError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.mensagem),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      builder: (context, state) {
        final cubit = context.read<TransacaoCubit>();

        return Scaffold(
          body: Builder(
            builder: (context) {
              if (state is TransacaoInitial ||
                  state is TransacaoLoading) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              if (state is TransacaoError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          state.mensagem,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: cubit.carregar,
                          child: const Text(
                            'Tentar novamente',
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (state is TransacaoEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.receipt_long_outlined,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Nenhuma transação cadastrada',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Registre sua primeira movimentação.',
                      ),
                    ],
                  ),
                );
              }

              return construirLista(cubit.transacoes);
            },
          ),
          floatingActionButton:
              state is TransacaoLoading
                  ? null
                  : FloatingActionButton.extended(
                      onPressed: () => abrirFormulario(),
                      icon: const Icon(Icons.add),
                      label: const Text('Nova transação'),
                    ),
        );
      },
    );
  }
}