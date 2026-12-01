import 'package:flutter/material.dart';
import '../../core/database/app_database.dart';
import '../../core/utils/money_utils.dart';
import '../../repositories/orcamento_repository.dart';

class OrcamentoForm extends StatefulWidget {
  final List<Categoria> categorias;
  final Orcamento? orcamento;
  const OrcamentoForm({super.key, required this.categorias, this.orcamento});
  @override
  State<OrcamentoForm> createState() => _OrcamentoFormState();
}

class _OrcamentoFormState extends State<OrcamentoForm> {
  final _key = GlobalKey<FormState>();
  late final TextEditingController _limite;
  late final TextEditingController _mes;
  String? _categoria;
  @override
  void initState() {
    super.initState();
    final o = widget.orcamento;
    _limite = TextEditingController(text: o == null ? '' : (o.valorLimite / 100).toStringAsFixed(2).replaceAll('.', ','));
    _mes = TextEditingController(text: o?.mesReferencia ?? mesDe(DateTime.now()));
    _categoria = o?.categoriaId;
  }
  @override
  void dispose() { _limite.dispose(); _mes.dispose(); super.dispose(); }
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.orcamento == null ? 'Novo orçamento' : 'Editar orçamento'),
    content: SizedBox(width: 380, child: SingleChildScrollView(child: Form(key: _key, child: Column(mainAxisSize: MainAxisSize.min, children: [
      DropdownButtonFormField<String>(initialValue: _categoria, isExpanded: true,
        decoration: const InputDecoration(labelText: 'Categoria de despesa', border: OutlineInputBorder()),
        items: [for (final c in widget.categorias) DropdownMenuItem(value: c.id, child: Text(c.nome))],
        onChanged: widget.orcamento != null ? null : (v) => setState(() => _categoria = v),
        validator: (v) => v == null ? 'Selecione uma categoria' : null),
      const SizedBox(height: 16),
      TextFormField(controller: _mes, readOnly: widget.orcamento != null,
        decoration: const InputDecoration(labelText: 'Mês (AAAA-MM)', hintText: '2026-12', border: OutlineInputBorder()),
        validator: (v) => RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(v ?? '') ? null : 'Informe um mês válido'),
      const SizedBox(height: 16),
      TextFormField(controller: _limite, keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: const InputDecoration(labelText: 'Limite', prefixText: 'R\$ ', border: OutlineInputBorder()),
        validator: (v) => (MoneyUtils.paraCentavos(v ?? '') ?? 0) <= 0 ? 'Informe um limite positivo' : null),
    ])))),
    actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
      FilledButton(onPressed: () { if (_key.currentState!.validate()) Navigator.pop(context, {'categoria': _categoria!, 'mes': _mes.text, 'limite': MoneyUtils.paraCentavos(_limite.text)!}); }, child: const Text('Salvar'))],
  );
}
