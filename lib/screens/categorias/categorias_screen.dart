import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/database/app_database.dart';
import '../../cubits/categoria/categoria_cubit.dart';
import '../../cubits/categoria/categoria_state.dart';

class CategoriasScreen extends StatelessWidget {
  const CategoriasScreen({super.key});

  static const cores = [
    'FF398367',
    'FFE57373',
    'FF64B5F6',
    'FFFFB74D',
    'FF9575CD',
    'FF78909C',
  ];

  static const icones = <String, IconData>{
    'alimentacao': Icons.restaurant,
    'transporte': Icons.directions_car,
    'casa': Icons.home,
    'compras': Icons.shopping_bag,
    'salario': Icons.payments,
    'lazer': Icons.sports_esports,
    'saude': Icons.favorite,
    'outros': Icons.category,
  };

  Color obterCor(String valor) {
    return Color(
      int.tryParse(valor, radix: 16) ?? 0xFF398367,
    );
  }

  Future<void> abrirFormulario(
    BuildContext context, {
    Categoria? categoria,
  }) async {
    final cubit = context.read<CategoriaCubit>();

    String nome = categoria?.nome ?? '';

    final formKey = GlobalKey<FormState>();

    String tipo = categoria?.tipo ?? 'despesa';
    String cor = categoria?.cor ?? cores.first;
    String icone = categoria?.icone ?? 'outros';

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              title: Text(
                categoria == null
                    ? 'Nova categoria'
                    : 'Editar categoria',
              ),
              content: SingleChildScrollView(
                child: Form(
                  key: formKey,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment:
                        CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        initialValue: nome,
                        onChanged: (v) => nome = v,
                        maxLength: 100,
                        decoration: const InputDecoration(
                          labelText: 'Nome da categoria',
                          border: OutlineInputBorder(),
                        ),
                        validator: (valor) {
                          if (valor == null ||
                              valor.trim().isEmpty) {
                            return 'Informe um nome';
                          }
                          return null;
                        },
                      ),

                      const SizedBox(height: 12),

                      DropdownButtonFormField<String>(
                        initialValue: tipo,
                        decoration: const InputDecoration(
                          labelText: 'Tipo',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'receita',
                            child: Text('Receita'),
                          ),
                          DropdownMenuItem(
                            value: 'despesa',
                            child: Text('Despesa'),
                          ),
                        ],
                        onChanged: categoria != null
                            ? null
                            : (valor) {
                                setState(() {
                                  tipo = valor!;
                                });
                              },
                      ),

                      const SizedBox(height: 20),
                      const Text('Escolha uma cor'),
                      const SizedBox(height: 8),

                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: cores.map((opcao) {
                          return GestureDetector(
                            onTap: () {
                              setState(() => cor = opcao);
                            },
                            child: CircleAvatar(
                              backgroundColor:
                                  obterCor(opcao),
                              child: cor == opcao
                                  ? const Icon(
                                      Icons.check,
                                      color: Colors.white,
                                    )
                                  : null,
                            ),
                          );
                        }).toList(),
                      ),

                      const SizedBox(height: 20),
                      const Text('Escolha um ícone'),
                      const SizedBox(height: 8),

                      Wrap(
                        spacing: 4,
                        children: icones.entries.map((item) {
                          return ChoiceChip(
                            label: Icon(item.value),
                            selected: icone == item.key,
                            onSelected: (_) {
                              setState(() {
                                icone = item.key;
                              });
                            },
                          );
                        }).toList(),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Cancelar'),
                ),
                FilledButton(
                  onPressed: () {
                    if (formKey.currentState!.validate()) {
                      Navigator.pop(dialogContext, true);
                    }
                  },
                  child: const Text('Salvar'),
                ),
              ],
            );
          },
        );
      },
    );

    nome = nome.trim();
    if (confirmado != true || cubit.isClosed) return;

    if (categoria == null) {
      await cubit.criar(
        nome: nome,
        tipo: tipo,
        cor: cor,
        icone: icone,
      );
    } else {
      await cubit.atualizar(
        categoria: categoria,
        nome: nome,
        cor: cor,
        icone: icone,
      );
    }
  }

  Future<void> confirmarExclusao(
    BuildContext context,
    Categoria categoria,
  ) async {
    final cubit = context.read<CategoriaCubit>();

    final confirmado = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Excluir categoria?'),
        content: Text(
          'Deseja excluir "${categoria.nome}"? '
          'Os orçamentos vinculados também serão excluídos.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogContext, false);
            },
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(dialogContext, true);
            },
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmado == true && !cubit.isClosed) {
      await cubit.excluir(categoria);
    }
  }

  Widget construirLista(
    BuildContext context,
    List<Categoria> categorias,
  ) {
    final receitas = categorias
        .where((c) => c.tipo == 'receita')
        .toList();

    final despesas = categorias
        .where((c) => c.tipo == 'despesa')
        .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (despesas.isNotEmpty) ...[
          const Text(
            'Despesas',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          ...despesas.map(
            (c) => construirItem(context, c),
          ),
          const SizedBox(height: 24),
        ],
        if (receitas.isNotEmpty) ...[
          const Text(
            'Receitas',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          ...receitas.map(
            (c) => construirItem(context, c),
          ),
        ],
        const SizedBox(height: 80),
      ],
    );
  }

  Widget construirItem(
    BuildContext context,
    Categoria categoria,
  ) {
    final cor = obterCor(categoria.cor);

    return Card(
      elevation: 0,
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: cor,
          child: Icon(
            icones[categoria.icone] ?? Icons.category,
            color: Colors.white,
          ),
        ),
        title: Text(categoria.nome),
        subtitle: Text(
          categoria.tipo == 'receita'
              ? 'Receita'
              : 'Despesa',
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (acao) {
            if (acao == 'editar') {
              abrirFormulario(
                context,
                categoria: categoria,
              );
            }

            if (acao == 'excluir') {
              confirmarExclusao(context, categoria);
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<CategoriaCubit, CategoriaState>(
      listener: (context, state) {
        if (state is CategoriaSuccess) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.mensagem)),
          );
        }

        if (state is CategoriaError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.mensagem),
              backgroundColor: Colors.red,
            ),
          );
        }
      },
      builder: (context, state) {
        final cubit = context.read<CategoriaCubit>();

        return Scaffold(
          body: Builder(
            builder: (context) {
              if (state is CategoriaInitial) {
                return const Center(
                  child: Text('Preparando categorias...'),
                );
              }

              if (state is CategoriaLoading) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              if (state is CategoriaError) {
                return Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 48,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          state.mensagem,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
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

              if (state is CategoriaEmpty) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.category_outlined,
                        size: 64,
                        color: Colors.grey.shade400,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'Nenhuma categoria cadastrada',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Crie sua primeira categoria.',
                      ),
                    ],
                  ),
                );
              }

              if (state is CategoriaLoaded) {
                return construirLista(
                  context,
                  state.categorias,
                );
              }

              if (state is CategoriaSuccess) {
                return construirLista(
                  context,
                  cubit.categorias,
                );
              }

              return const SizedBox.shrink();
            },
          ),
          floatingActionButton:
              state is CategoriaLoading
                  ? null
                  : FloatingActionButton.extended(
                      onPressed: () =>
                          abrirFormulario(context),
                      icon: const Icon(Icons.add),
                      label: const Text('Nova categoria'),
                    ),
        );
      },
    );
  }
}