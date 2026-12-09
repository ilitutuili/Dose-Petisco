// Ponto de entrada do Dose & Petisco: prepara o Flutter e inicia a árvore do app.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'telas/tela_autenticacao.dart';
import 'telas/tela_inicial.dart';
import 'servicos/armazenamento_local.dart';
import 'estado/estado_app.dart';
import 'tema/tema_app.dart';

/// Registra o Provider global com serviços locais e restaura sessão/preferências.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(store: LocalStore())..restoreSession(),
      child: const DosePetiscoApp(),
    ),
  );
}

/// Aplica tema, escala de texto e animações conforme preferências persistidas.
class DosePetiscoApp extends StatelessWidget {
  const DosePetiscoApp({super.key});

  @override
  Widget build(BuildContext context) => Consumer<AppState>(
    builder: (context, state, _) => MaterialApp(
      title: 'Dose & Petisco',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: state.themeMode,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(state.textScale),
          disableAnimations: state.reduceMotion,
        ),
        child: child ?? const SizedBox.shrink(),
      ),
      home: const AppGate(),
    ),
  );
}

/// Guarda de navegação: só mostra as áreas do app após autenticação local.
class AppGate extends StatelessWidget {
  const AppGate({super.key});

  @override
  Widget build(BuildContext context) => context.watch<AppState>().user == null
      ? const AuthScreen()
      : const HomeScreen();
}
