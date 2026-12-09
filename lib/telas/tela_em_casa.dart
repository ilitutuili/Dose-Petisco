import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado/estado_app.dart';
import '../tema/tema_app.dart';
import '../componentes/titulo_secao.dart';
import 'detalhe_drink.dart';
import '../utilitarios/traducao_app.dart';

/// Tela de busca de receitas que aproveita ingredientes disponíveis em casa.
class PantryScreen extends StatefulWidget {
  const PantryScreen({super.key});

  @override
  State<PantryScreen> createState() => _PantryScreenState();
}

/// Mantém o campo editável e transforma sugestões em ingredientes selecionados.
class _PantryScreenState extends State<PantryScreen> {
  final _ingredient = TextEditingController();
  static const _suggestions = [
    'Gin',
    'Vodka',
    'Rum',
    'Cachaça',
    'Tequila',
    'Whisky',
    'Gengibre',
    'Cerveja de gengibre',
    'Limão',
    'Suco de limão',
    'Açúcar',
    'Xarope simples',
    'Água com gás',
    'Tônica',
    'Refrigerante de cola',
    'Hortelã',
    'Laranja',
    'Abacaxi',
    'Gelo',
    'Campari',
    'Vermute',
    'Azeitona',
  ];

  @override
  void dispose() {
    _ingredient.dispose();
    super.dispose();
  }

  /// Aceita entrada livre ou sugestão e transfere o ingrediente para o estado.
  void _add(AppState state, [String? value]) {
    state.addHomeIngredient(value ?? _ingredient.text);
    _ingredient.clear();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final suggestions = state.isEnglish
        ? const [
            'Gin',
            'Vodka',
            'Rum',
            'Cachaça',
            'Tequila',
            'Whiskey',
            'Ginger',
            'Ginger beer',
            'Lime',
            'Lime juice',
            'Sugar',
            'Simple syrup',
            'Soda water',
            'Tonic water',
            'Cola',
            'Mint',
            'Orange',
            'Pineapple',
            'Ice',
            'Campari',
            'Vermouth',
            'Olive',
          ]
        : _suggestions;
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 28),
      children: [
        Text(
          tr(context, 'O que tem em casa?', 'What do you have at home?'),
          style: TextStyle(
            fontSize: 23,
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          tr(
            context,
            'Adicione os ingredientes disponíveis e veja quais drinks você consegue preparar.',
            'Add the ingredients you have and see which drinks you can make.',
          ),
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _ingredient,
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _add(state),
                decoration: InputDecoration(
                  hintText: tr(
                    context,
                    'Ex.: gim, limão, açúcar ou gengibre',
                    'Try: gin, lime, sugar, or ginger',
                  ),
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              tooltip: tr(context, 'Adicionar ingrediente', 'Add ingredient'),
              onPressed: () => _add(state),
              icon: const Icon(Icons.add),
              style: IconButton.styleFrom(
                backgroundColor: wine,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(
          tr(context, 'Sugestões', 'Suggestions'),
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 7,
          runSpacing: 0,
          children: suggestions
              .map(
                (item) => ActionChip(
                  label: Text(item),
                  onPressed: () => _add(state, item),
                ),
              )
              .toList(),
        ),
        if (state.homeIngredients.isNotEmpty) ...[
          const SizedBox(height: 10),
          SectionTitle(tr(context, 'Seus ingredientes', 'Your ingredients')),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: state.homeIngredients
                .map(
                  (item) => InputChip(
                    label: Text(item),
                    onDeleted: () => state.removeHomeIngredient(item),
                    deleteIconColor: wine,
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 48,
            child: FilledButton.icon(
              onPressed: state.loadingHomeDrinks ? null : state.findHomeDrinks,
              icon: state.loadingHomeDrinks
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.local_bar),
              label: Text(
                state.loadingHomeDrinks
                    ? tr(
                        context,
                        'Procurando receitas...',
                        'Finding recipes...',
                      )
                    : tr(context, 'Encontrar drinks', 'Find drinks'),
              ),
              style: FilledButton.styleFrom(backgroundColor: wine),
            ),
          ),
        ],
        if (state.homeDrinksError != null) ...[
          const SizedBox(height: 16),
          Text(
            state.isEnglish
                ? 'Could not search recipes. Check your connection and try again.'
                : state.homeDrinksError!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (!state.loadingHomeDrinks && state.homeDrinks.isNotEmpty) ...[
          const SizedBox(height: 22),
          SectionTitle(
            tr(
              context,
              'Você pode preparar (${state.homeDrinks.length})',
              'You can make (${state.homeDrinks.length})',
            ),
          ),
          const SizedBox(height: 8),
          ...state.homeDrinks.map((drink) => _drinkTile(context, drink)),
        ],
        if (!state.loadingHomeDrinks && state.almostHomeDrinks.isNotEmpty) ...[
          const SizedBox(height: 18),
          SectionTitle(
            tr(context, 'Falta só um ingrediente', 'Missing one ingredient'),
          ),
          const SizedBox(height: 8),
          ...state.almostHomeDrinks.map(
            (drink) => _drinkTile(context, drink, almost: true),
          ),
        ],
        if (!state.loadingHomeDrinks && state.relatedHomeDrinks.isNotEmpty) ...[
          const SizedBox(height: 18),
          SectionTitle(
            tr(
              context,
              'Também levam um ingrediente relacionado',
              'Also use a related ingredient',
            ),
          ),
          const SizedBox(height: 4),
          Text(
            tr(
              context,
              'Confira os detalhes: a receita pode usar uma variação, como cerveja ou refrigerante de gengibre.',
              'Check each recipe: it may use a related ingredient, such as ginger beer or ginger ale.',
            ),
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 8),
          ...state.relatedHomeDrinks.map(
            (drink) => _drinkTile(context, drink, related: true),
          ),
        ],
        if (state.homeIngredients.isNotEmpty &&
            !state.loadingHomeDrinks &&
            state.homeDrinks.isEmpty &&
            state.almostHomeDrinks.isEmpty &&
            state.relatedHomeDrinks.isEmpty &&
            state.homeDrinksError == null)
          Padding(
            padding: const EdgeInsets.only(top: 20),
            child: Text(
              tr(
                context,
                'Não encontrei drinks que usem esses ingredientes. Tente adicionar outros itens.',
                'No drinks using these ingredients were found. Try adding other items.',
              ),
            ),
          ),
      ],
    );
  }

  /// Linha de resultado que distingue receita possível, quase possível e relacionada.
  Widget _drinkTile(
    BuildContext context,
    Map<String, dynamic> drink, {
    bool almost = false,
    bool related = false,
  }) {
    final image = drink['strDrinkThumb']?.toString() ?? '';
    final relatedLabel =
        drink['_relatedIngredient']?.toString() == 'ginger beer'
        ? tr(context, 'cerveja de gengibre', 'ginger beer')
        : drink['_relatedIngredient']?.toString() == 'ginger ale'
        ? tr(context, 'refrigerante de gengibre', 'ginger ale')
        : drink['_relatedIngredient']?.toString() ?? '';
    return Card(
      color: Theme.of(context).cardColor,
      margin: const EdgeInsets.only(bottom: 10),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        leading: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: image.isEmpty
              ? Container(
                  width: 52,
                  height: 52,
                  color: Theme.of(context).colorScheme.surfaceContainerHighest,
                  child: Icon(
                    Icons.local_bar,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                )
              : Image.network(
                  image,
                  width: 52,
                  height: 52,
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => Container(
                    width: 52,
                    height: 52,
                    color: Theme.of(
                      context,
                    ).colorScheme.surfaceContainerHighest,
                    child: Icon(
                      Icons.local_bar,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
        ),
        title: Text(
          drink['strDrink']?.toString() ?? 'Drink',
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text(
          related
              ? tr(
                  context,
                  'Usa: $relatedLabel · confira o que falta',
                  'Uses: $relatedLabel · check what else is needed',
                )
              : almost
              ? tr(
                  context,
                  'Falta: ${drink['_missingIngredient'] ?? '1 ingrediente'}',
                  'Missing: ${drink['_missingIngredient'] ?? '1 ingredient'}',
                )
              : tr(
                  context,
                  'Você tem os ingredientes',
                  'You have the ingredients',
                ),
        ),
        trailing: Icon(
          Icons.chevron_right,
          color: Theme.of(context).colorScheme.primary,
        ),
        onTap: () => showDrinkDetail(context, drink),
      ),
    );
  }
}
