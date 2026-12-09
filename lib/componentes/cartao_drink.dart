import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../modelos/item_favorito.dart';
import '../estado/estado_app.dart';
import '../telas/detalhe_drink.dart';
import 'estrelas_avaliacao.dart';

/// Cartão responsivo de drink com nota, favorito e abertura dos detalhes.
class DrinkCard extends StatelessWidget {
  const DrinkCard({super.key, required this.item});
  final Map<String, dynamic> item;

  /// Usa imagem remota quando disponível e ícone local como alternativa.
  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final id = state.drinkId(item);
    final name = item['strDrink'] as String? ?? 'Drink';
    final image = item['strDrinkThumb'] as String? ?? '';
    final placeholder = ColoredBox(
      color: Theme.of(context).colorScheme.surfaceContainerHighest,
      child: Icon(
        Icons.local_bar,
        size: 48,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
    final imageWidget = image.isEmpty
        ? placeholder
        : Image.network(
            image,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stack) => placeholder,
          );
    return InkWell(
      onTap: () => showDrinkDetail(context, item),
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
          boxShadow: [
            BoxShadow(
              color: Theme.of(
                context,
              ).colorScheme.shadow.withValues(alpha: 0.18),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              flex: 6,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  imageWidget,
                  if (item['_popularRank'] != null)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '#${item['_popularRank']}',
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.onPrimary,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: CircleAvatar(
                      backgroundColor: Theme.of(context).cardColor,
                      child: IconButton(
                        icon: Icon(
                          state.isSaved(id)
                              ? Icons.favorite
                              : Icons.favorite_border,
                          color: Theme.of(context).colorScheme.primary,
                          size: 20,
                        ),
                        onPressed: () => state.toggleFavorite(
                          FavoriteItem(
                            id: id,
                            name: name,
                            kind: 'drink',
                            image: image,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(11, 4, 11, 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        RatingStars(
                          rating: state.averageRating(id, drinkName: name),
                          size: 14,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          '${state.reviewCount(id, drinkName: name)}',
                          style: TextStyle(
                            fontSize: 11,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
