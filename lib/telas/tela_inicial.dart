import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado/estado_app.dart';
import '../tema/tema_app.dart';
import '../componentes/titulo_secao.dart';
import '../componentes/cartao_drink.dart';
import '../componentes/lista_favoritos.dart';
import '../componentes/campo_entrada.dart';
import '../componentes/estado_vazio.dart';
import 'tela_populares.dart';
import 'detalhe_drink.dart';
import 'tela_em_casa.dart';
import 'tela_configuracoes.dart';
import '../utilitarios/traducao_app.dart';

/// Casca principal: abas de início, explorar, populares, ingredientes e favoritos.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

/// Controla busca com debounce e inicializa dados ao abrir a área autenticada.
class _HomeScreenState extends State<HomeScreen> {
  final search = TextEditingController();
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<AppState>().loadAllDrinks();
      context.read<AppState>().loadDrinkOfDay();
    });
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Dose & Petisco',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
        actions: [
          IconButton(
            tooltip: tr(context, 'Configurações', 'Settings'),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const SettingsScreen()),
            ),
            icon: const Icon(Icons.settings_outlined),
          ),
          IconButton(
            tooltip: tr(context, 'Sair', 'Log out'),
            onPressed: () => context.read<AppState>().logout(),
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: IndexedStack(
        index: state.tab,
        children: [
          home(state),
          catalog(state),
          const PopularScreen(),
          const PantryScreen(),
          const FavoriteList(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: state.tab,
        onDestinationSelected: context.read<AppState>().selectTab,
        destinations: [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: tr(context, 'Início', 'Home'),
          ),
          NavigationDestination(
            icon: Icon(Icons.explore_outlined),
            selectedIcon: Icon(Icons.explore),
            label: tr(context, 'Explorar', 'Explore'),
          ),
          NavigationDestination(
            icon: Icon(Icons.local_fire_department_outlined),
            selectedIcon: Icon(Icons.local_fire_department),
            label: tr(context, 'Populares', 'Popular'),
          ),
          NavigationDestination(
            icon: Icon(Icons.kitchen_outlined),
            selectedIcon: Icon(Icons.kitchen),
            label: tr(context, 'Em casa', 'At home'),
          ),
          NavigationDestination(
            icon: Icon(Icons.favorite_border),
            selectedIcon: Icon(Icons.favorite),
            label: tr(context, 'Favoritos', 'Favorites'),
          ),
        ],
      ),
    );
  }

  /// Monta a tela de início, incluindo o drink do dia e chamadas às áreas do app.
  Widget home(AppState state) {
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 12, 18, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${tr(context, 'Olá', 'Hello')}, ${state.user?.name}',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                ),
                Text(
                  tr(
                    context,
                    'Uma nova inspiração para brindar hoje.',
                    'A fresh idea for your toast today.',
                  ),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 20),
                SectionTitle(tr(context, 'Drink do dia', 'Drink of the day')),
                const SizedBox(height: 8),
                if (state.loadingDrinkOfDay && state.drinkOfDay == null)
                  const Padding(
                    padding: EdgeInsets.all(28),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (state.drinkOfDay == null)
                  Card(
                    color: Theme.of(context).cardColor,
                    child: Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.drinkOfDayError ??
                                tr(
                                  context,
                                  'Sorteando seu drink...',
                                  'Picking your drink...',
                                ),
                          ),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            onPressed: state.loadingDrinkOfDay
                                ? null
                                : context.read<AppState>().loadDrinkOfDay,
                            icon: const Icon(Icons.refresh),
                            label: Text(
                              tr(context, 'Tentar novamente', 'Try again'),
                            ),
                            style: FilledButton.styleFrom(
                              backgroundColor: wine,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  _featuredDailyDrink(context, state.drinkOfDay!),
                  Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    children: [
                      Text(
                        tr(
                          context,
                          '${state.drinksDrawnThisYear} drinks sorteados neste ano',
                          '${state.drinksDrawnThisYear} drinks drawn this year',
                        ),
                        style: TextStyle(
                          fontSize: 12,
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      TextButton.icon(
                        onPressed: state.loadingDrinkOfDay
                            ? null
                            : context.read<AppState>().drawAnotherDrinkOfDay,
                        icon: state.loadingDrinkOfDay
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.shuffle),
                        label: Text(
                          tr(context, 'Sortear novamente', 'Draw another'),
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 12),
                SectionTitle(
                  tr(context, 'Continue explorando', 'Keep exploring'),
                ),
                const SizedBox(height: 8),
                _homeAction(
                  context,
                  icon: Icons.explore,
                  title: tr(context, 'Catálogo de drinks', 'Drink catalog'),
                  subtitle: tr(
                    context,
                    '${state.totalDrinkCount} receitas · em ordem alfabética',
                    '${state.totalDrinkCount} recipes · alphabetical',
                  ),
                  onTap: () => context.read<AppState>().selectTab(1),
                ),
                _homeAction(
                  context,
                  icon: Icons.local_fire_department,
                  title: tr(context, 'Os 100 populares', 'Top 100 drinks'),
                  subtitle: tr(
                    context,
                    'Acesse o ranking de popularidade',
                    'Browse the popularity ranking',
                  ),
                  onTap: () => context.read<AppState>().selectTab(2),
                ),
                _homeAction(
                  context,
                  icon: Icons.favorite,
                  title: tr(context, 'Meus favoritos', 'My favorites'),
                  subtitle: tr(
                    context,
                    'Seus drinks e petiscos salvos',
                    'Your saved drinks and snacks',
                  ),
                  onTap: () => context.read<AppState>().selectTab(4),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// Cartão principal do sorteio diário com foto, ação de novo sorteio e detalhes.
  Widget _featuredDailyDrink(BuildContext context, Map<String, dynamic> drink) {
    final image = drink['strDrinkThumb']?.toString() ?? '';
    return Card(
      elevation: 2,
      clipBehavior: Clip.antiAlias,
      color: Theme.of(context).cardColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: InkWell(
        onTap: () => showDrinkDetail(context, drink),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Stack(
              alignment: Alignment.bottomLeft,
              children: [
                SizedBox(
                  height: 190,
                  width: double.infinity,
                  child: image.isEmpty
                      ? ColoredBox(
                          color: Theme.of(
                            context,
                          ).colorScheme.surfaceContainerHighest,
                          child: Center(
                            child: Icon(
                              Icons.local_bar,
                              color: Theme.of(context).colorScheme.primary,
                              size: 56,
                            ),
                          ),
                        )
                      : Image.network(
                          image,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => ColoredBox(
                            color: Theme.of(
                              context,
                            ).colorScheme.surfaceContainerHighest,
                            child: Center(
                              child: Icon(
                                Icons.local_bar,
                                color: Theme.of(context).colorScheme.primary,
                                size: 56,
                              ),
                            ),
                          ),
                        ),
                ),
                Container(
                  height: 112,
                  width: double.infinity,
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0xE62D1119)],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  bottom: 12,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: .14),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: .3),
                      ),
                    ),
                    child: Text(
                      '${tr(context, 'Drink do dia', 'Drink of the day')} · ${DateTime.now().day.toString().padLeft(2, '0')}/${DateTime.now().month.toString().padLeft(2, '0')}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    drink['strDrink']?.toString() ?? 'Drink',
                    style: TextStyle(
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    tr(
                      context,
                      'Receita da API · toque para ver ingredientes e preparo',
                      'Recipe · tap to see ingredients and instructions',
                    ),
                    style: TextStyle(
                      fontSize: 12,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      decoration: BoxDecoration(
                        color: Theme.of(context).colorScheme.primary,
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.visibility_outlined,
                            size: 17,
                            color: Theme.of(context).colorScheme.onPrimary,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            tr(context, 'Ver receita', 'View recipe'),
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.onPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Atalho reutilizável para abrir outra área ou aplicar um filtro rápido.
  Widget _homeAction(
    BuildContext context, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) => Card(
    color: Theme.of(context).cardColor,
    child: ListTile(
      leading: Icon(icon, color: Theme.of(context).colorScheme.primary),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)),
      subtitle: Text(subtitle),
      trailing: const Icon(Icons.chevron_right),
      onTap: onTap,
    ),
  );

  /// Catálogo paginado com busca, filtros e estados de carregamento/erro.
  Widget catalog(AppState state) {
    final visibleDrinks = _filteredDrinks(state);
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${tr(context, 'Olá', 'Hello')}, ${state.user?.name}',
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  tr(
                    context,
                    'O que vamos preparar hoje?',
                    'What shall we make today?',
                  ),
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primary,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.wine_bar,
                        color: Theme.of(context).colorScheme.onPrimary,
                        size: 34,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              tr(
                                context,
                                'Um brinde ao seu momento',
                                'A toast to your moment',
                              ),
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.onPrimary,
                                fontWeight: FontWeight.bold,
                                fontSize: 18,
                              ),
                            ),
                            Text(
                              tr(
                                context,
                                'Inspire-se em receitas e combinações.',
                                'Find inspiration in recipes and pairings.',
                              ),
                              style: TextStyle(
                                color: Theme.of(
                                  context,
                                ).colorScheme.onPrimary.withValues(alpha: .78),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 18),
                TextField(
                  controller: search,
                  textInputAction: TextInputAction.search,
                  onChanged: (value) {
                    setState(() {});
                    _searchDebounce?.cancel();
                    if (value.trim().isEmpty) {
                      if (context.read<AppState>().selectedExploreFilter ==
                          null) {
                        context.read<AppState>().loadAllDrinks();
                      } else {
                        context.read<AppState>().loadDrinks();
                      }
                      return;
                    }
                    _searchDebounce = Timer(
                      const Duration(milliseconds: 450),
                      () {
                        if (mounted) {
                          context.read<AppState>().loadDrinks(
                            query: value.trim(),
                          );
                        }
                      },
                    );
                  },
                  onSubmitted: (value) {
                    _searchDebounce?.cancel();
                    context.read<AppState>().loadDrinks(query: value.trim());
                  },
                  decoration:
                      appInput(
                        tr(context, 'Buscar drink', 'Search drinks'),
                        Icons.search,
                      ).copyWith(
                        suffixIcon: IconButton(
                          icon: const Icon(Icons.clear),
                          onPressed: () {
                            _searchDebounce?.cancel();
                            search.clear();
                            setState(() {});
                            final appState = context.read<AppState>();
                            if (appState.selectedExploreFilter == null) {
                              appState.loadAllDrinks();
                            } else {
                              appState.loadDrinks();
                            }
                          },
                        ),
                      ),
                ),
                const SizedBox(height: 14),
                Text(
                  tr(context, 'Descubra por ocasião', 'Discover by occasion'),
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 2,
                  children:
                      const [
                            (
                              'refreshing',
                              'Refrescantes',
                              'Refreshing',
                              Icons.ac_unit,
                            ),
                            (
                              'non_alcoholic',
                              'Sem álcool',
                              'Non-alcoholic',
                              Icons.no_drinks_outlined,
                            ),
                            (
                              'easy',
                              'Fáceis de preparar',
                              'Easy to make',
                              Icons.timer_outlined,
                            ),
                            (
                              'aperitif',
                              'Para acompanhar petiscos',
                              'Pairs with snacks',
                              Icons.restaurant_outlined,
                            ),
                            (
                              'classic',
                              'Clássicos',
                              'Classics',
                              Icons.stars_outlined,
                            ),
                            (
                              'citrus',
                              'Cítricos',
                              'Citrus',
                              Icons.brightness_5_outlined,
                            ),
                            (
                              'tropical',
                              'Tropicais',
                              'Tropical',
                              Icons.beach_access_outlined,
                            ),
                            (
                              'strong',
                              'Fortes',
                              'Strong',
                              Icons.local_fire_department_outlined,
                            ),
                            (
                              'low_abv',
                              'Baixo teor alcoólico',
                              'Low alcohol',
                              Icons.speed_outlined,
                            ),
                            (
                              'frozen',
                              'Frozen',
                              'Frozen',
                              Icons.ac_unit_outlined,
                            ),
                            (
                              'creamy',
                              'Cremosos',
                              'Creamy',
                              Icons.icecream_outlined,
                            ),
                            ('hot', 'Quentes', 'Hot', Icons.whatshot_outlined),
                            (
                              'fruity',
                              'Frutados',
                              'Fruity',
                              Icons.spa_outlined,
                            ),
                            (
                              'best_rated',
                              'Melhores avaliados',
                              'Top rated',
                              Icons.star_outline_rounded,
                            ),
                          ]
                          .map(
                            (filter) => FilterChip(
                              avatar: Icon(filter.$4, size: 17),
                              label: Text(
                                state.isEnglish ? filter.$3 : filter.$2,
                              ),
                              selected:
                                  state.selectedExploreFilter == filter.$1,
                              onSelected: (selected) =>
                                  context.read<AppState>().selectExploreFilter(
                                    selected ? filter.$1 : null,
                                    query: search.text.trim(),
                                  ),
                              selectedColor: Theme.of(
                                context,
                              ).colorScheme.primary.withValues(alpha: .18),
                              checkmarkColor: Theme.of(
                                context,
                              ).colorScheme.primary,
                            ),
                          )
                          .toList(),
                ),
                const SizedBox(height: 18),
                SectionTitle(
                  search.text.isEmpty
                      ? tr(
                          context,
                          'Drinks · ${state.drinks.length} de ${state.totalDrinkCount}',
                          'Drinks · ${state.drinks.length} of ${state.totalDrinkCount}',
                        )
                      : tr(
                          context,
                          'Resultados · ${visibleDrinks.length}',
                          'Results · ${visibleDrinks.length}',
                        ),
                ),
              ],
            ),
          ),
        ),
        if (state.loading)
          const SliverToBoxAdapter(child: LinearProgressIndicator()),
        if (state.selectedExploreFilter == 'best_rated' &&
            state.drinkReviews.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Theme.of(
                    context,
                  ).colorScheme.primary.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.star_outline_rounded,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        tr(
                          context,
                          'Ainda não há avaliações salvas neste aparelho. Drinks avaliados aparecerão primeiro; os demais ficam em ordem alfabética.',
                          'There are no ratings saved on this device yet. Rated drinks will appear first; the others follow alphabetically.',
                        ),
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        if (state.error != null)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    state.isEnglish
                        ? 'Could not load drinks. Check your connection and try again.'
                        : state.error!,
                  ),
                  TextButton.icon(
                    onPressed: () {
                      final appState = context.read<AppState>();
                      if (appState.selectedExploreFilter == null) {
                        appState.loadAllDrinks();
                      } else {
                        appState.loadDrinks(query: search.text.trim());
                      }
                    },
                    icon: const Icon(Icons.refresh),
                    label: Text(tr(context, 'Tentar novamente', 'Try again')),
                  ),
                ],
              ),
            ),
          ),
        if (!state.loading && visibleDrinks.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: EmptyState(
              icon: state.selectedExploreFilter == 'best_rated'
                  ? Icons.star_outline_rounded
                  : Icons.search_off,
              title: state.selectedExploreFilter == 'best_rated'
                  ? tr(
                      context,
                      'Ainda não há drinks avaliados',
                      'No drinks have ratings yet',
                    )
                  : tr(context, 'Nenhum drink encontrado', 'No drinks found'),
              message: state.selectedExploreFilter == 'best_rated'
                  ? tr(
                      context,
                      'Avalie um drink ou carregue mais receitas para ver o ranking.',
                      'Rate a drink or load more recipes to see the ranking.',
                    )
                  : tr(
                      context,
                      'Tente buscar por outro nome ou ajustar os filtros.',
                      'Try another name or adjust the filters.',
                    ),
            ),
          ),
        if (!state.loading && visibleDrinks.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate(
                (context, index) => DrinkCard(item: visibleDrinks[index]),
                childCount: visibleDrinks.length,
              ),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                // Dá mais altura ao conteúdo dos cards nas larguras compactas.
                childAspectRatio: MediaQuery.sizeOf(context).width < 380
                    ? .9
                    : 1.08,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
              ),
            ),
          ),
        if (search.text.isEmpty && state.drinks.length < state.totalDrinkCount)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
              child: OutlinedButton.icon(
                onPressed: state.loadingMore
                    ? null
                    : context.read<AppState>().loadMoreDrinks,
                icon: state.loadingMore
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.add),
                label: Text(
                  state.loadingMore
                      ? tr(context, 'Carregando...', 'Loading...')
                      : tr(
                          context,
                          'Carregar mais drinks (${state.drinks.length}/${state.totalDrinkCount})',
                          'Load more drinks (${state.drinks.length}/${state.totalDrinkCount})',
                        ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  /// Aplica a busca local à página atual sem alterar a fonte de dados do estado.
  List<Map<String, dynamic>> _filteredDrinks(AppState state) {
    final query = search.text.trim().toLowerCase();
    final drinks = state.selectedExploreFilter == 'best_rated'
        ? state.exploreDrinks
        : state.drinks;
    if (query.isEmpty) return drinks;
    return drinks
        .where(
          (drink) => (drink['strDrink'] as String? ?? '')
              .toLowerCase()
              .contains(query),
        )
        .toList();
  }
}
