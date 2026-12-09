import 'package:flutter/material.dart';

/// Renderiza nota média ou um controle interativo de 1 a 5 estrelas.
class RatingStars extends StatelessWidget {
  const RatingStars({
    super.key,
    required this.rating,
    this.size = 17,
    this.onChanged,
  });

  final double rating;
  final double size;
  final ValueChanged<int>? onChanged;

  /// Com callback, cada estrela vira uma ação de seleção para a pessoa.
  @override
  Widget build(BuildContext context) {
    const gold = Color(0xFFF2B544);
    final empty = Theme.of(context).colorScheme.outlineVariant;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(5, (index) {
        final value = index + 1;
        final icon = rating >= value
            ? Icons.star_rounded
            : rating >= value - .5
            ? Icons.star_half_rounded
            : Icons.star_outline_rounded;
        final star = Icon(
          icon,
          size: size,
          color: rating >= value - .5 ? gold : empty,
        );
        return onChanged == null
            ? star
            : IconButton(
                tooltip: '$value',
                onPressed: () => onChanged!(value),
                visualDensity: VisualDensity.compact,
                constraints: BoxConstraints.tightFor(
                  width: size + 10,
                  height: size + 12,
                ),
                padding: EdgeInsets.zero,
                icon: star,
              );
      }),
    );
  }
}
