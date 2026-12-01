import 'package:flutter/material.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/money_utils.dart';

class CarteiraForm extends StatefulWidget {
  final Carteira? carteira;

  const CarteiraForm({
    super.key,
    this.carteira,
  });

  @override
  State<CarteiraForm> createState() =>
      _CarteiraFormState();
}

class _CarteiraFormState extends State<CarteiraForm> {
  final formKey = GlobalKey<FormState>();

  late final TextEditingController nomeController;
  late final TextEditingController saldoController;

  late String tipo;

  @override
  void initState() {
    super.initState();

    nomeController = TextEditingController(
      text: widget.carteira?.nome ?? '',
    );

    saldoController = TextEditingController(
      text: widget.carteira == null
          ? '0,00'
          : (widget.carteira!.saldoInicial / 100)
              .toStringAsFixed(2)
              .replaceAll('.', ','),
    );

    tipo = widget.carteira?.tipo ?? 'dinheiro';
  }

  @override
  void dispose() {
    nomeController.dispose();
    saldoController.dispose();

    super.dispose();
  }

  void salvar() {
    if (!formKey.currentState!.validate()) return;

    Navigator.pop(context, {
      'nome': nomeController.text.trim(),
      'tipo': tipo,
      'saldoInicial': MoneyUtils.paraCentavos(
        saldoController.text,
      )!,
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.carteira == null
            ? 'Nova carteira'
            : 'Editar carteira',
      ),
      content: SingleChildScrollView(
        child: Form(
          key: formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: nomeController,
                maxLength: 100,
                decoration: const InputDecoration(
                  labelText: 'Nome da carteira',
                  hintText: 'Ex.: Nubank',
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

              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                initialValue: tipo,
                decoration: const InputDecoration(
                  labelText: 'Tipo de carteira',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'dinheiro',
                    child: Text('Dinheiro em espécie'),
                  ),
                  DropdownMenuItem(
                    value: 'conta_corrente',
                    child: Text('Conta corrente'),
                  ),
                  DropdownMenuItem(
                    value: 'poupanca',
                    child: Text('Poupança'),
                  ),
                  DropdownMenuItem(
                    value: 'cartao',
                    child: Text('Cartão'),
                  ),
                ],
                onChanged: (valor) {
                  if (valor != null) {
                    setState(() => tipo = valor);
                  }
                },
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: saldoController,
                keyboardType:
                    const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Saldo inicial',
                  prefixText: 'R\$ ',
                  border: OutlineInputBorder(),
                ),
                validator: (valor) {
                  if (MoneyUtils.paraCentavos(
                        valor ?? '',
                      ) ==
                      null) {
                    return 'Informe um valor válido';
                  }

                  return null;
                },
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: salvar,
          child: const Text('Salvar'),
        ),
      ],
    );
  }
}