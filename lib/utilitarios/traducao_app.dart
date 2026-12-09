// Utilitário de tradução simples, lendo o idioma atual do Provider.
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../estado/estado_app.dart';

/// Escolhe o texto em português ou inglês para a tela que está sendo montada.
String tr(BuildContext context, String portuguese, String english) =>
    context.watch<AppState>().isEnglish ? english : portuguese;
