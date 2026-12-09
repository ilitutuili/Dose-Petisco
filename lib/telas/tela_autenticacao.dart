import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado/estado_app.dart';
import '../tema/tema_app.dart';
import '../componentes/campo_entrada.dart';
import '../utilitarios/traducao_app.dart';

/// Tela local de login/cadastro, com validação e adaptação para teclado aberto.
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});
  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

/// Mantém os campos do formulário e apresenta o resultado da autenticação.
class _AuthScreenState extends State<AuthScreen> {
  final form = GlobalKey<FormState>();
  final email = TextEditingController();
  final password = TextEditingController();
  final name = TextEditingController();
  bool creating = false, busy = false, hidePassword = true;
  String? error;

  @override
  void dispose() {
    email.dispose();
    password.dispose();
    name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Card(
            color: Theme.of(context).cardColor,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(28),
            ),
            child: Padding(
              padding: const EdgeInsets.all(26),
              child: Form(
                key: form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Container(
                      height: 76,
                      width: 76,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: wine,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(
                        Icons.local_bar_rounded,
                        color: Colors.white,
                        size: 38,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      creating
                          ? tr(context, 'Crie sua conta', 'Create your account')
                          : tr(
                              context,
                              'Seu próximo brinde',
                              'Your next toast',
                            ),
                      style: TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      creating
                          ? tr(
                              context,
                              'Entre para salvar seus favoritos.',
                              'Sign in to save your favorites.',
                            )
                          : tr(
                              context,
                              'Drinks e petiscos para bons momentos.',
                              'Drinks and snacks for good times.',
                            ),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (creating) ...[
                      TextFormField(
                        controller: name,
                        decoration: appInput(
                          tr(context, 'Nome', 'Name'),
                          Icons.person_outline,
                        ),
                        validator: (v) => v == null || v.trim().isEmpty
                            ? tr(
                                context,
                                'Informe seu nome.',
                                'Enter your name.',
                              )
                            : null,
                      ),
                      const SizedBox(height: 12),
                    ],
                    TextFormField(
                      controller: email,
                      keyboardType: TextInputType.emailAddress,
                      decoration: appInput('E-mail', Icons.email_outlined),
                      validator: (v) => v == null || !v.contains('@')
                          ? tr(
                              context,
                              'Digite um e-mail válido.',
                              'Enter a valid email address.',
                            )
                          : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: password,
                      obscureText: hidePassword,
                      decoration:
                          appInput(
                            tr(context, 'Senha', 'Password'),
                            Icons.lock_outline,
                          ).copyWith(
                            suffixIcon: IconButton(
                              icon: Icon(
                                hidePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                              onPressed: () =>
                                  setState(() => hidePassword = !hidePassword),
                            ),
                          ),
                      validator: (v) => v == null || v.length < 6
                          ? tr(
                              context,
                              'Use pelo menos 6 caracteres.',
                              'Use at least 6 characters.',
                            )
                          : null,
                    ),
                    if (error != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                          error!,
                          style: const TextStyle(color: Colors.red),
                        ),
                      ),
                    const SizedBox(height: 20),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: wine,
                        padding: const EdgeInsets.all(15),
                      ),
                      onPressed: busy ? null : submit,
                      child: Text(
                        busy
                            ? tr(context, 'Aguarde...', 'Please wait...')
                            : creating
                            ? tr(context, 'Criar conta', 'Create account')
                            : tr(context, 'Entrar', 'Sign in'),
                      ),
                    ),
                    TextButton(
                      onPressed: () => setState(() {
                        creating = !creating;
                        error = null;
                      }),
                      child: Text(
                        creating
                            ? tr(
                                context,
                                'Já tenho conta · Entrar',
                                'I already have an account · Sign in',
                              )
                            : tr(
                                context,
                                'Criar uma conta',
                                'Create an account',
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );

  /// Valida o formulário e delega a criação/entrada ao estado do app.
  Future<void> submit() async {
    if (!form.currentState!.validate()) return;
    setState(() => busy = true);
    final result = await context.read<AppState>().authenticate(
      email.text,
      password.text,
      name: creating ? name.text : null,
    );
    if (mounted) {
      setState(() {
        busy = false;
        error = result;
      });
    }
  }
}
