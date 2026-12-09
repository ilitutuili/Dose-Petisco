import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado/estado_app.dart';
import '../utilitarios/traducao_app.dart';

/// Preferências do tema, idioma, preparo e dados da conta local.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(title: Text(tr(context, 'Configurações', 'Settings'))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
        children: [
          _section(
            context,
            tr(context, 'Aparência e idioma', 'Appearance and language'),
          ),
          _card(context, [
            ListTile(
              leading: _icon(context, Icons.palette_outlined),
              title: Text(tr(context, 'Tema', 'Theme')),
              trailing: DropdownButton<String>(
                value: state.themePreference,
                items: [
                  DropdownMenuItem(
                    value: 'system',
                    child: Text(tr(context, 'Sistema', 'System')),
                  ),
                  DropdownMenuItem(
                    value: 'light',
                    child: Text(tr(context, 'Claro', 'Light')),
                  ),
                  DropdownMenuItem(
                    value: 'dark',
                    child: Text(tr(context, 'Escuro', 'Dark')),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) state.setThemePreference(value);
                },
              ),
            ),
            const Divider(height: 1),
            ListTile(
              leading: _icon(context, Icons.language),
              title: Text(tr(context, 'Idioma', 'Language')),
              subtitle: DropdownButton<String>(
                isExpanded: true,
                value: state.languageCode,
                items: const [
                  DropdownMenuItem(
                    value: 'pt',
                    child: Text('Português (Brasil)'),
                  ),
                  DropdownMenuItem(value: 'en', child: Text('English')),
                ],
                onChanged: (value) {
                  if (value != null) state.setLanguageCode(value);
                },
              ),
            ),
          ]),
          _section(
            context,
            tr(context, 'Preferências de drinks', 'Drink preferences'),
          ),
          _card(context, [
            SwitchListTile(
              secondary: _icon(context, Icons.no_drinks_outlined),
              title: Text(
                tr(
                  context,
                  'Mostrar apenas drinks sem álcool',
                  'Show non-alcoholic drinks only',
                ),
              ),
              subtitle: Text(
                tr(
                  context,
                  'Aplica a preferência ao explorar e buscar receitas.',
                  'Applies to browsing and recipe searches.',
                ),
              ),
              value: state.nonAlcoholicOnly,
              onChanged: state.setNonAlcoholicOnly,
            ),
            const Divider(height: 1),
            ListTile(
              leading: _icon(context, Icons.straighten),
              title: Text(
                tr(context, 'Unidades de medida', 'Measurement units'),
              ),
              trailing: DropdownButton<String>(
                value: state.measurementUnit,
                items: [
                  DropdownMenuItem(value: 'ml', child: const Text('ml')),
                  DropdownMenuItem(value: 'oz', child: const Text('oz')),
                  DropdownMenuItem(
                    value: 'both',
                    child: Text(tr(context, 'ml e oz', 'ml and oz')),
                  ),
                ],
                onChanged: (value) {
                  if (value != null) state.setMeasurementUnit(value);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 6, 16, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(
                      context,
                      'Porções da receita: ${state.servings}',
                      'Recipe servings: ${state.servings}',
                    ),
                  ),
                  Slider(
                    value: state.servings.toDouble(),
                    min: 1,
                    max: 12,
                    divisions: 11,
                    label: '${state.servings}',
                    onChanged: (value) => state.setServings(value.round()),
                  ),
                ],
              ),
            ),
          ]),
          _section(context, tr(context, 'Acessibilidade', 'Accessibility')),
          _card(context, [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(tr(context, 'Tamanho do texto', 'Text size')),
                  Slider(
                    value: state.textScale,
                    min: .9,
                    max: 1.4,
                    divisions: 5,
                    label: '${(state.textScale * 100).round()}%',
                    onChanged: state.setTextScale,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            SwitchListTile(
              secondary: _icon(context, Icons.motion_photos_off_outlined),
              title: Text(
                tr(context, 'Reduzir animações', 'Reduce animations'),
              ),
              value: state.reduceMotion,
              onChanged: state.setReduceMotion,
            ),
          ]),
          _section(context, tr(context, 'Conta', 'Account')),
          _card(context, [
            ListTile(
              leading: _icon(context, Icons.person_outline),
              title: Text(state.user?.name ?? ''),
              subtitle: Text(state.user?.email ?? ''),
            ),
            const Divider(height: 1),
            ListTile(
              leading: _icon(context, Icons.edit_outlined),
              title: Text(tr(context, 'Alterar nome', 'Change name')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _editName(context, state),
            ),
            ListTile(
              leading: _icon(context, Icons.lock_outline),
              title: Text(tr(context, 'Trocar senha', 'Change password')),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => _changePassword(context, state),
            ),
          ]),
          _section(
            context,
            tr(context, 'Privacidade e informações', 'Privacy and information'),
          ),
          _card(context, [
            ExpansionTile(
              leading: _icon(context, Icons.privacy_tip_outlined),
              title: Text(tr(context, 'Privacidade', 'Privacy')),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Text(
                  tr(
                    context,
                    'Sua conta, favoritos e preferências são armazenados localmente neste aparelho. As receitas são carregadas pela internet usando a API 24cocktails.',
                    'Your account, favorites, and preferences are stored locally on this device. Recipes are loaded over the internet from the 24cocktails API.',
                  ),
                ),
              ],
            ),
            const Divider(height: 1),
            ExpansionTile(
              leading: _icon(context, Icons.info_outline),
              title: Text(
                tr(context, 'Sobre o Dose & Petisco', 'About Dose & Petisco'),
              ),
              childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              children: [
                Text(
                  tr(
                    context,
                    'Receitas fornecidas por 24cocktails.com. As medidas e instruções podem variar; confira os ingredientes antes de preparar.',
                    'Recipes provided by 24cocktails.com. Measurements and instructions may vary; check the ingredients before preparing.',
                  ),
                ),
              ],
            ),
          ]),
          const SizedBox(height: 18),
          Center(
            child: Text(
              'Dose & Petisco · 1.0.0',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ),
        ],
      ),
    );
  }

  /// Cabeçalho visual usado para agrupar as opções da tela.
  Widget _section(BuildContext context, String title) => Padding(
    padding: const EdgeInsets.fromLTRB(4, 20, 4, 8),
    child: Text(
      title,
      style: Theme.of(context).textTheme.titleMedium?.copyWith(
        color: Theme.of(context).colorScheme.primary,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  /// Compartilha a moldura dos grupos de configurações.
  Widget _card(BuildContext context, List<Widget> children) => Card(
    color: Theme.of(context).cardColor,
    child: Column(children: children),
  );

  /// Aplica a cor de destaque padrão aos ícones desta tela.
  Icon _icon(BuildContext context, IconData icon) =>
      Icon(icon, color: Theme.of(context).colorScheme.primary);

  // Abre o formulário de nome e salva o valor validado na conta atual.
  Future<void> _editName(BuildContext context, AppState state) async {
    final controller = TextEditingController(text: state.user?.name ?? '');
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Alterar nome', 'Change name')),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(labelText: tr(context, 'Nome', 'Name')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(tr(context, 'Cancelar', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, controller.text),
            child: Text(tr(context, 'Salvar', 'Save')),
          ),
        ],
      ),
    );
    controller.dispose();
    if (name == null || !context.mounted) return;
    final error = await state.changeAccountName(name);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? tr(context, 'Nome atualizado.', 'Name updated.'),
        ),
      ),
    );
  }

  // Solicita senha atual e nova senha, exibindo o resultado da validação.
  Future<void> _changePassword(BuildContext context, AppState state) async {
    final current = TextEditingController();
    final next = TextEditingController();
    final values = await showDialog<List<String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr(context, 'Trocar senha', 'Change password')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: current,
              obscureText: true,
              decoration: InputDecoration(
                labelText: tr(context, 'Senha atual', 'Current password'),
              ),
            ),
            TextField(
              controller: next,
              obscureText: true,
              decoration: InputDecoration(
                labelText: tr(
                  context,
                  'Nova senha (mínimo 6 caracteres)',
                  'New password (at least 6 characters)',
                ),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(tr(context, 'Cancelar', 'Cancel')),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, [current.text, next.text]),
            child: Text(tr(context, 'Salvar', 'Save')),
          ),
        ],
      ),
    );
    current.dispose();
    next.dispose();
    if (values == null || !context.mounted) return;
    final error = await state.changeAccountPassword(values[0], values[1]);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          error ?? tr(context, 'Senha atualizada.', 'Password updated.'),
        ),
      ),
    );
  }
}
