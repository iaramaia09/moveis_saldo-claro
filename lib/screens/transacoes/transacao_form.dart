import 'dart:typed_data';
import 'package:image_picker/image_picker.dart';
import '../../core/services/receipt_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/money_utils.dart';
import '../../repositories/transacao_repository.dart';

class TransacaoForm extends StatefulWidget {
  final List<Categoria> categorias;
  final List<Carteira> carteiras;
  final TransacaoResumo? resumo;
  final ReceiptService recibos;

  const TransacaoForm({
    super.key,
    required this.categorias,
    required this.carteiras,
    this.resumo,
    required this.recibos,
  });

  @override
  State<TransacaoForm> createState() =>
      _TransacaoFormState();
}

class _TransacaoFormState extends State<TransacaoForm> {
  final formKey = GlobalKey<FormState>();

  late final TextEditingController descricaoController;
  late final TextEditingController valorController;

  late String tipo;
  late DateTime data;

  String? categoriaId;
  String? carteiraId;
  String? comprovante;
  bool selecionando = false;

  @override
  void initState() {
    super.initState();

    final transacao = widget.resumo?.transacao;

    descricaoController = TextEditingController(
      text: transacao?.descricao ?? '',
    );

    valorController = TextEditingController(
      text: transacao == null
          ? ''
          : (transacao.valor / 100)
              .toStringAsFixed(2)
              .replaceAll('.', ','),
    );

    tipo = widget.resumo?.categoria.tipo ?? 'despesa';

    categoriaId = transacao?.categoriaId;
    carteiraId = transacao?.carteiraId;
    comprovante = transacao?.comprovanteUrl;

    data = transacao?.data.toLocal() ?? DateTime.now();
  }

  @override
  void dispose() {
    descricaoController.dispose();
    valorController.dispose();

    super.dispose();
  }

  Future<void> selecionarData() async {
    final escolhida = await showDatePicker(
      context: context,
      initialDate: data,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100),
    );

    if (escolhida != null && mounted) {
      setState(() => data = escolhida);
    }
  }

  Future<void> escolherComprovante(ImageSource source) async {
    setState(() => selecionando = true);
    try {
      final resultado = await widget.recibos.escolher(source);
      if (mounted && resultado != null) setState(() => comprovante = resultado);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
    } finally { if (mounted) setState(() => selecionando = false); }
  }

  void salvar() {
    if (!formKey.currentState!.validate()) return;

    Navigator.pop(context, {
      'categoriaId': categoriaId!,
      'carteiraId': carteiraId!,
      'valor': MoneyUtils.paraCentavos(
        valorController.text,
      )!,
      'descricao': descricaoController.text.trim(),
      'data': data,
      'comprovanteUrl': comprovante,
    });
  }

  @override
  Widget build(BuildContext context) {
    final categoriasFiltradas = widget.categorias
        .where((c) => c.tipo == tipo)
        .toList();

    return AlertDialog(
      title: Text(
        widget.resumo == null
            ? 'Nova transação'
            : 'Editar transação',
      ),
      content: SizedBox(
        width: 400,
        child: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment:
                  CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(
                      value: 'despesa',
                      label: Text('Despesa'),
                      icon: Icon(Icons.arrow_upward),
                    ),
                    ButtonSegment(
                      value: 'receita',
                      label: Text('Receita'),
                      icon: Icon(Icons.arrow_downward),
                    ),
                  ],
                  selected: {tipo},
                  onSelectionChanged: (valores) {
                    setState(() {
                      tipo = valores.first;
                      categoriaId = null;
                    });
                  },
                ),

                const SizedBox(height: 20),

                TextFormField(
                  controller: valorController,
                  keyboardType:
                      const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Valor',
                    prefixText: 'R\$ ',
                    hintText: '0,00',
                    border: OutlineInputBorder(),
                  ),
                  validator: (texto) {
                    final valor =
                        MoneyUtils.paraCentavos(texto ?? '');

                    if (valor == null || valor <= 0) {
                      return 'Informe um valor positivo';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 16),

                TextFormField(
                  controller: descricaoController,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Descrição',
                    hintText: 'Ex.: Compras no mercado',
                    border: OutlineInputBorder(),
                  ),
                  validator: (texto) {
                    if (texto == null ||
                        texto.trim().isEmpty) {
                      return 'Informe uma descrição';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 12),

                DropdownButtonFormField<String>(
                  key: ValueKey(tipo),
                  initialValue: categoriasFiltradas.any(
                    (c) => c.id == categoriaId,
                  )
                      ? categoriaId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Categoria',
                    border: OutlineInputBorder(),
                  ),
                  items: categoriasFiltradas.map((c) {
                    return DropdownMenuItem(
                      value: c.id,
                      child: Text(c.nome),
                    );
                  }).toList(),
                  onChanged: (valor) {
                    setState(() => categoriaId = valor);
                  },
                  validator: (valor) {
                    if (valor == null) {
                      return 'Selecione uma categoria';
                    }

                    return null;
                  },
                ),

                if (categoriasFiltradas.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text(
                      'Cadastre uma categoria deste tipo '
                      'antes de continuar.',
                    ),
                  ),

                const SizedBox(height: 16),

                DropdownButtonFormField<String>(
                  initialValue: widget.carteiras.any(
                    (c) => c.id == carteiraId,
                  )
                      ? carteiraId
                      : null,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Carteira',
                    border: OutlineInputBorder(),
                  ),
                  items: widget.carteiras.map((c) {
                    return DropdownMenuItem(
                      value: c.id,
                      child: Text(c.nome),
                    );
                  }).toList(),
                  onChanged: (valor) {
                    setState(() => carteiraId = valor);
                  },
                  validator: (valor) {
                    if (valor == null) {
                      return 'Selecione uma carteira';
                    }

                    return null;
                  },
                ),

                const SizedBox(height: 16),

                OutlinedButton.icon(
                  onPressed: selecionarData,
                  icon: const Icon(Icons.calendar_today),
                  label: Text(
                    DateFormat('dd/MM/yyyy').format(data),
                  ),
                ),
                const SizedBox(height: 12),
                const Text('Comprovante (opcional)'),
                Wrap(spacing: 8, children: [
                  OutlinedButton.icon(onPressed: selecionando ? null : () => escolherComprovante(ImageSource.camera), icon: const Icon(Icons.camera_alt_outlined), label: const Text('Câmera')),
                  OutlinedButton.icon(onPressed: selecionando ? null : () => escolherComprovante(ImageSource.gallery), icon: const Icon(Icons.photo_library_outlined), label: const Text('Galeria')),
                  if (comprovante != null) TextButton(onPressed: selecionando ? null : () => setState(() => comprovante = null), child: const Text('Remover')),
                ]),
                if (selecionando) const LinearProgressIndicator(),
                if (comprovante != null) FutureBuilder<Uint8List>(key: ValueKey(comprovante), future: widget.recibos.carregar(comprovante!), builder: (context, snapshot) {
                  if (snapshot.hasError) return const Text('Comprovante anexado; visualização indisponível offline.');
                  if (!snapshot.hasData) return const LinearProgressIndicator();
                  return Image.memory(snapshot.data!, height: 150, fit: BoxFit.contain, errorBuilder: (_, e, stack) => const Text('Imagem não suportada.'));
                }),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: selecionando ? null : salvar,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}