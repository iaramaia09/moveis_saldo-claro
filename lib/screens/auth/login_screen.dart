import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class LoginScreen extends StatefulWidget {
  final SupabaseClient client;
  const LoginScreen({super.key,required this.client});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController(), password = TextEditingController();
  final form = GlobalKey<FormState>();
  bool signup = false, busy = false, hide = true;
  String? message;
  @override
  void dispose() { email.dispose(); password.dispose(); super.dispose(); }
  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() { busy = true; message = null; });
    try {
      if (signup) {
        final result = await widget.client.auth.signUp(email: email.text.trim(), password: password.text);
        if (mounted && result.session == null) setState(() { signup = false; message = 'Confirme seu e-mail e depois entre na conta.'; });
      } else { await widget.client.auth.signInWithPassword(email: email.text.trim(),password: password.text); }
    } on AuthException catch (e) { if (mounted) setState(() => message = e.message); }
    catch (_) { if (mounted) setState(() => message = 'Não foi possível conectar. Confira a internet e a configuração do Supabase.'); }
    finally { if (mounted) setState(() => busy = false); }
  }
  @override
  Widget build(BuildContext context) => Scaffold(body: Center(child: SingleChildScrollView(padding: const EdgeInsets.all(24),child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 420),child: Card(child: Padding(padding: const EdgeInsets.all(24),child: Form(key: form,child: Column(mainAxisSize: MainAxisSize.min,crossAxisAlignment: CrossAxisAlignment.stretch,children: [
    const Icon(Icons.account_balance_wallet_outlined,size: 56,color: Color(0xFF194D3B)),const SizedBox(height: 16),Text('Saldo Claro',textAlign: TextAlign.center,style: Theme.of(context).textTheme.headlineMedium),Text(signup?'Crie sua conta':'Entre para sincronizar seus dados',textAlign: TextAlign.center),const SizedBox(height: 24),
    TextFormField(controller: email,enabled: !busy,keyboardType: TextInputType.emailAddress,decoration: const InputDecoration(labelText: 'E-mail',border: OutlineInputBorder()),validator: (v) => (v??'').contains('@')?null:'Informe um e-mail válido'),const SizedBox(height: 16),
    TextFormField(controller: password,enabled: !busy,obscureText: hide,decoration: InputDecoration(labelText: 'Senha',border: const OutlineInputBorder(),suffixIcon: IconButton(onPressed: () => setState(() => hide = !hide),icon: Icon(hide?Icons.visibility:Icons.visibility_off))),validator: (v) => (v??'').length<6?'Informe pelo menos 6 caracteres':null),const SizedBox(height: 20),
    if (message != null) Padding(padding: const EdgeInsets.only(bottom: 12),child: Text(message!)),
    FilledButton(onPressed: busy?null:submit,child: Text(busy?'Processando...':signup?'Criar conta':'Entrar')),
    TextButton(onPressed: busy?null:() => setState(() { signup = !signup; message = null; }),child: Text(signup?'Já tenho uma conta':'Criar uma conta')),
    const Text('O primeiro acesso exige internet. Depois, os dados ficam disponíveis localmente.',textAlign: TextAlign.center),
  ]))))))));
}
