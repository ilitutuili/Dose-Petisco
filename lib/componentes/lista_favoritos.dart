import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../estado/estado_app.dart';
import 'titulo_secao.dart';
import 'estado_vazio.dart';
import '../utilitarios/traducao_app.dart';

/// Lista os favoritos da conta atual ou explica como salvar o primeiro item.
class FavoriteList extends StatelessWidget {
  const FavoriteList({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final favorites = state.saved;
    if (favorites.isEmpty) {
      return EmptyState(
        icon: Icons.favorite_border,
        title: tr(
          context,
          'Seus favoritos aparecerão aqui',
          'Your favorites will appear here',
        ),
        message: tr(
          context,
          'Toque no coração de um drink para salvá-lo.',
          'Tap a drink’s heart to save it here.',
        ),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        SectionTitle(tr(context, 'Seus favoritos', 'Your favorites')),
        const SizedBox(height: 12),
        ...favorites.map(
          (item) => Card(
            margin: const EdgeInsets.only(bottom: 8),
            clipBehavior: Clip.antiAlias,
            child: ListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 6,
              ),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: item.image.isNotEmpty
                    ? Image.network(
                        item.image,
                        width: 56,
                        height: 56,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => SizedBox(
                          width: 56,
                          height: 56,
                          child: Icon(
                            Icons.restaurant,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      )
                    : SizedBox(
                        width: 56,
                        height: 56,
                        child: Icon(
                          Icons.restaurant,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
              ),
              title: Text(
                item.name,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              subtitle: Text(
                item.kind == 'drink'
                    ? tr(context, 'Drink', 'Drink')
                    : tr(context, 'Petisco', 'Snack'),
              ),
              trailing: IconButton(
                icon: Icon(
                  Icons.favorite,
                  color: Theme.of(context).colorScheme.primary,
                ),
                onPressed: () => context.read<AppState>().toggleFavorite(item),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
