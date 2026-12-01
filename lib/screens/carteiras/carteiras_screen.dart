import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/money_utils.dart';

import '../../cubits/carteira/carteira_cubit.dart';
import '../../cubits/carteira/carteira_state.dart';

import '../../repositories/carteira_repository.dart';

import 'carteira_form.dart';

class CarteirasScreen extends StatelessWidget {
  const CarteirasScreen({super.key});

  String nomeTipo(String tipo) {
    switch (tipo) {
      case 'dinheiro':
        return 'Dinheiro em espécie';
      case 'conta_corrente':
        return 'Conta corrente';
      case 'poupanca':
        return 'Poupança';
      case 'cartao':
        return 'Cartão';
      default:
        return tipo;
    }
  }

  IconData iconeTipo(String tipo) {
    switch (tipo) {
      case 'dinheiro':
        return Icons.payments_outlined;
      case 'conta_corrente':
        return Icons.account_balance_outlined;
      case 'poupanca':
        return Icons.savings_outlined;
      case 'cartao':
        return Icons.credit_card;
      default:
        return Icons.wallet_outlined;
    }
  }

  Future<void> abrirFormulario(
    BuildContext context, {
    Carteira? carteira,
  }) async {
    final cubit = context.read<CarteiraCubit>();

    final resultado =
        await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => CarteiraForm(
        carteira: carteira,
      ),
    );

    if (resultado == null || cubit.isClosed) return;

    if (carteira == null) {
      await cubit.criar(
        nome: resultado['nome'] as String,
        tipo: resultado['tipo'] as String,
        saldoInicial: resultado['saldoInicial'] as int,
      );
    } else {
      await cubit.atualizar(
        carteira: carteira,
        nome: resultado['nome'] as String,
        tipo: resultado['tipo'] as String,
        saldoInicial: resultado['saldoInicial'] as int,
      );
    }
  }

  Future<void> confirmarExclusao(
    BuildContext context,
    Carteira carteira,
  ) async {
    final cubit = context.read<CarteiraCubit>();

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir carteira?'),
        content: Text(
          'Deseja excluir "${carteira.nome}"?',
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
      await cubit.excluir(carteira);
    }
  }

  Widget construirLista(
    BuildContext context,
    List<CarteiraResumo> carteiras,
  ) {
    final saldoTotal = carteiras.fold<int>(
      0,
      (total, item) => total + item.saldoAtual,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: const Color(0xFF194D3B),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment:
                CrossAxisAlignment.start,
            children: [
              const Text(
                'Saldo total das carteiras',
                style: TextStyle(
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                MoneyUtils.formatar(saldoTotal),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 30,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 24),

        const Text(
          'Minhas carteiras',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),

        const SizedBox(height: 12),

        ...carteiras.map((item) {
          final carteira = item.carteira;

          return Card(
            elevation: 0,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: ListTile(
                leading: CircleAvatar(
                  backgroundColor:
                      const Color(0xFFDCECE3),
                  child: Icon(
                    iconeTipo(carteira.tipo),
                    color: const Color(0xFF194D3B),
                  ),
                ),
                title: Text(
                  carteira.nome,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment:
                      CrossAxisAlignment.start,
                  children: [
                    Text(nomeTipo(carteira.tipo)),
                    const SizedBox(height: 8),
                    Text(
                      MoneyUtils.formatar(
                        item.saldoAtual,
                      ),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: item.saldoAtual < 0
                            ? Colors.red
                            : const Color(0xFF194D3B),
                      ),
                    ),
                  ],
                ),
                trailing: PopupMenuButton<String>(
                  onSelected: (acao) {
                    if (acao == 'editar') {
                      abrirFormulario(
                        context,
                        carteira: carteira,
                      );
                    }

                    if (acao == 'excluir') {
                      confirmarExclusao(
                        context,
                        carteira,
                      );
                    }
                  },
                  itemBuilder: (_) => const [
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
            ),
          );
        }),

        const SizedBox(height: 80),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CarteiraCubit, CarteiraState>(
      listener: (context, state) {
        if (state is CarteiraSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.mensagem),
            ),
          );
        }

        if (state is CarteiraError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.mensagem),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      builder: (context, state) {
        final cubit = context.read<CarteiraCubit>();

        return Scaffold(
          body: Builder(
            builder: (context) {
              if (state is CarteiraInitial) {
                return const Center(
                  child: Text('Preparando carteiras...'),
                );
              }

              if (state is CarteiraLoading) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              if (state is CarteiraError) {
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
                        const SizedBox(height: 16),
                        OutlinedButton(
                          onPressed: () => cubit.carregar(),
                          child: const Text(
                            'Tentar novamente',
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }

              if (state is CarteiraEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.wallet_outlined,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Nenhuma carteira cadastrada',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Crie sua primeira carteira.',
                      ),
                    ],
                  ),
                );
              }

              if (state is CarteiraLoaded) {
                return construirLista(
                  context,
                  state.carteiras,
                );
              }

              if (state is CarteiraSuccess) {
                return construirLista(
                  context,
                  cubit.carteiras,
                );
              }

              return const SizedBox.shrink();
            },
          ),
          floatingActionButton:
              state is CarteiraLoading
                  ? null
                  : FloatingActionButton.extended(
                      onPressed: () =>
                          abrirFormulario(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Nova carteira'),
                    ),
        );
      },
    );
  }
}