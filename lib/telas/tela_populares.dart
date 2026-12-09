import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado/estado_app.dart';
import '../componentes/cartao_drink.dart';
import '../componentes/titulo_secao.dart';
import '../componentes/estado_vazio.dart';
import '../utilitarios/traducao_app.dart';

/// Vitrine dos 100 populares; resolve detalhes ao tocar em nomes do ranking.
class PopularScreen extends StatelessWidget {
  const PopularScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final popularDrinks = state.visiblePopularDrinks;
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SectionTitle(
                  tr(context, 'Os 100 mais populares', 'Top 100 most popular'),
                ),
                const SizedBox(height: 6),
                Text(
                  tr(
                    context,
                    'Em ordem de popularidade · ranking anual',
                    'Ranked by popularity',
                  ),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  tr(
                    context,
                    'A aba Explorar tem ${state.totalDrinkCount} receitas em português, carregadas em blocos.',
                    'Explore has ${state.totalDrinkCount} recipes, loaded in batches.',
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (state.loading)
          const SliverToBoxAdapter(child: LinearProgressIndicator()),
        if (state.error != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                children: [
                  Text(
                    state.isEnglish
                        ? 'Could not load drinks. Check your connection and try again.'
                        : state.error!,
                  ),
                  TextButton.icon(
                    onPressed: () => context.read<AppState>().loadAllDrinks(),
                    icon: const Icon(Icons.refresh),
                    label: Text(tr(context, 'Tentar novamente', 'Try again')),
                  ),
                ],
              ),
            ),
          ),
        if (!state.loading && popularDrinks.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _PopularDrinkCard(
                  item: popularDrinks[index],
                  languageCode: state.languageCode,
                ),
                childCount: popularDrinks.length,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                // Aumenta a altura dos cards em telefones estreitos para caber nota e título.
                childAspectRatio: MediaQuery.sizeOf(context).width < 380
                    ? .9
                    : 1.08,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
            ),
          ),
        if (!state.loading && popularDrinks.isEmpty && state.error == null)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: Icons.local_bar_outlined,
              title: tr(
                context,
                'Os drinks populares aparecerão aqui',
                'Popular drinks will appear here',
              ),
              message: tr(
                context,
                'Carregue a lista de drinks na aba Explorar.',
                'Load the drink list in Explore first.',
              ),
            ),
          ),
      ],
    );
  }
}

// Cartão com estado próprio enquanto procura o drink correspondente na API.
class _PopularDrinkCard extends StatefulWidget {
  const _PopularDrinkCard({required this.item, required this.languageCode});
  final Map<String, dynamic> item;
  final String languageCode;

  @override
  State<_PopularDrinkCard> createState() => _PopularDrinkCardState();
}

// Guarda o resultado resolvido e evita atualizar após o widget ser removido.
class _PopularDrinkCardState extends State<_PopularDrinkCard> {
  Map<String, dynamic>? resolved;

  @override
  void initState() {
    super.initState();
    _resolve();
  }

  @override
  void didUpdateWidget(covariant _PopularDrinkCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item['_needsNameLookup'] != widget.item['_needsNameLookup'] ||
        oldWidget.languageCode != widget.languageCode) {
      resolved = null;
      _resolve();
    }
  }

  /// Busca imagem e receita quando a API local só conhece o nome do ranking.
  Future<void> _resolve() async {
    final match = await context.read<AppState>().resolvePopularDrink(
      widget.item,
    );
    if (mounted && match != null) setState(() => resolved = match);
  }

  @override
  Widget build(BuildContext context) =>
      DrinkCard(item: resolved ?? widget.item);
}
