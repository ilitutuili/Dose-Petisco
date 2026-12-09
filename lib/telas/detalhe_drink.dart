// Mostra detalhes e preparo em painel rolável com nota e favorito do usuário.
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../modelos/item_favorito.dart';
import '../estado/estado_app.dart';
import '../tema/tema_app.dart';
import '../componentes/titulo_secao.dart';
import '../componentes/estrelas_avaliacao.dart';
import '../utilitarios/traducao_app.dart';

/// Busca detalhes sob demanda e mostra um resumo se a API estiver indisponível.
Future<void> showDrinkDetail(
  BuildContext context,
  Map<String, dynamic> item,
) async {
  final state = context.read<AppState>();
  Map<String, dynamic> drink = item;
  try {
    drink = await state.drinkDetails(item);
  } catch (_) {
    // Os dados resumidos ainda permitem mostrar o drink se a API falhar.
  }
  if (!context.mounted) return;

  final ingredients = <String>[];
  for (var index = 1; index <= 15; index++) {
    final ingredient = drink['strIngredient$index'];
    if (ingredient != null && ingredient.toString().trim().isNotEmpty) {
      final measure = drink['strMeasure$index'];
      final adjusted = _formatMeasure(
        measure?.toString() ?? '',
        state.measurementUnit,
        state.servings,
      );
      ingredients.add('$adjusted ${ingredient.toString()}'.trim());
    }
  }

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Theme.of(context).scaffoldBackgroundColor,
    builder: (sheetContext) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: .8,
      builder: (context, scrollController) => ListView(
        controller: scrollController,
        padding: const EdgeInsets.all(22),
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(22),
            child: Image.network(
              drink['strDrinkThumb'] ?? '',
              height: 230,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                height: 230,
                color: Theme.of(context).cardColor,
                child: Icon(
                  Icons.local_bar,
                  color: Theme.of(context).colorScheme.primary,
                  size: 64,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            drink['strDrink'] ?? 'Drink',
            style: TextStyle(
              fontSize: 25,
              fontWeight: FontWeight.bold,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
          Text(
            '${drink['strCategory'] ?? tr(context, 'Coquetel', 'Cocktail')} · ${drink['strAlcoholic'] ?? ''}',
          ),
          if ((drink['description'] as String? ?? '').isNotEmpty) ...[
            const SizedBox(height: 14),
            SectionTitle(
              tr(context, 'Curiosidade da receita', 'About this recipe'),
            ),
            Text(drink['description'] as String),
          ],
          if ((drink['base'] as String? ?? '').isNotEmpty ||
              (drink['method'] as String? ?? '').isNotEmpty ||
              (drink['garnish'] as String? ?? '').isNotEmpty) ...[
            const SizedBox(height: 14),
            SectionTitle(tr(context, 'Detalhes', 'Details')),
            if ((drink['base'] as String? ?? '').isNotEmpty)
              Text(
                '${tr(context, 'Destilado base', 'Base spirit')}: ${drink['base']}',
              ),
            if ((drink['method'] as String? ?? '').isNotEmpty)
              Text('${tr(context, 'Preparo', 'Method')}: ${drink['method']}'),
            if ((drink['garnish'] as String? ?? '').isNotEmpty)
              Text(
                '${tr(context, 'Decoração', 'Garnish')}: ${drink['garnish']}',
              ),
            if ((drink['ice'] as String? ?? '').isNotEmpty)
              Text('${tr(context, 'Gelo', 'Ice')}: ${drink['ice']}'),
          ],
          const SizedBox(height: 16),
          SectionTitle(tr(context, 'Ingredientes', 'Ingredients')),
          if (state.servings > 1)
            Text(
              tr(
                context,
                'Quantidades para ${state.servings} porções',
                'Amounts for ${state.servings} servings',
              ),
            ),
          ...ingredients.map(
            (ingredient) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text('• $ingredient'),
            ),
          ),
          const SizedBox(height: 14),
          SectionTitle(tr(context, 'Preparo', 'Preparation')),
          FilledButton.icon(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => _GuidedPreparationDialog(
                drinkName: drink['strDrink']?.toString() ?? 'Drink',
                instructions: drink['strInstructions']?.toString() ?? '',
                ingredients: ingredients,
                isEnglish: state.isEnglish,
              ),
            ),
            icon: const Icon(Icons.play_circle_outline),
            label: Text(
              tr(context, 'Começar preparo guiado', 'Start guided preparation'),
            ),
            style: FilledButton.styleFrom(backgroundColor: wine),
          ),
          const SizedBox(height: 10),
          Text(
            drink['strInstructions'] ??
                tr(
                  context,
                  'Consulte os ingredientes e prepare a gosto.',
                  'Check the ingredients and prepare to taste.',
                ),
          ),
          const SizedBox(height: 22),
          _DrinkReviewsSection(
            drinkId: state.drinkId(item),
            drinkName: item['strDrink']?.toString() ?? 'Drink',
            isEnglish: state.isEnglish,
          ),
          if ((drink['recipeUrl'] as String? ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () => launchUrl(
                Uri.parse(drink['recipeUrl'] as String),
                mode: LaunchMode.externalApplication,
              ),
              icon: const Icon(Icons.open_in_new),
              label: Text(
                tr(
                  context,
                  'Fonte e informações da receita',
                  'Recipe source and information',
                ),
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: () => state.toggleFavorite(
              FavoriteItem(
                id: item['idDrink'].toString(),
                name: item['strDrink'] as String? ?? 'Drink',
                kind: 'drink',
                image: item['strDrinkThumb'] as String? ?? '',
              ),
            ),
            icon: const Icon(Icons.favorite_border),
            label: Text(
              tr(context, 'Salvar nos favoritos', 'Save to favorites'),
            ),
            style: FilledButton.styleFrom(backgroundColor: wine),
          ),
        ],
      ),
    ),
  );
}

/// Editor e lista de avaliações locais vinculadas ao usuário autenticado.
class _DrinkReviewsSection extends StatefulWidget {
  const _DrinkReviewsSection({
    required this.drinkId,
    required this.drinkName,
    required this.isEnglish,
  });

  final String drinkId;
  final String drinkName;
  final bool isEnglish;

  @override
  State<_DrinkReviewsSection> createState() => _DrinkReviewsSectionState();
}

class _DrinkReviewsSectionState extends State<_DrinkReviewsSection> {
  final _comment = TextEditingController();
  int? _rating;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final state = context.read<AppState>();
      await state.loadDrinkReviews();
      if (!mounted) return;
      final previous = state.reviewByCurrentUser(
        widget.drinkId,
        drinkName: widget.drinkName,
      );
      setState(() {
        _rating = (previous?['rating'] as num?)?.toInt();
        _comment.text = previous?['comment']?.toString() ?? '';
      });
    });
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  /// Grava a avaliação e retorna ao modo de leitura após concluir.
  Future<void> _save() async {
    final rating = _rating;
    if (rating == null) return;
    setState(() => _saving = true);
    try {
      await context.read<AppState>().saveDrinkReview(
        widget.drinkId,
        rating: rating,
        comment: _comment.text,
        drinkName: widget.drinkName,
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            widget.isEnglish
                ? 'Could not save your review.'
                : 'Não foi possível salvar sua avaliação.',
          ),
        ),
      );
      return;
    }
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          widget.isEnglish
              ? 'Your review was saved.'
              : 'Sua avaliação foi salva.',
        ),
      ),
    );
  }

  /// Formata a data de avaliação conforme o idioma escolhido.
  String _dateLabel(String? raw) {
    final date = DateTime.tryParse(raw ?? '')?.toLocal();
    if (date == null) return '';
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    return widget.isEnglish
        ? '$month/$day/${date.year}'
        : '$day/$month/${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final reviews =
        [...state.reviewsForDrink(widget.drinkId, drinkName: widget.drinkName)]
          ..sort(
            (a, b) => (b['updatedAt']?.toString() ?? '').compareTo(
              a['updatedAt']?.toString() ?? '',
            ),
          );
    final comments = reviews
        .where((review) => (review['comment']?.toString() ?? '').isNotEmpty)
        .toList();
    final count = reviews.length;
    final average = state.averageRating(
      widget.drinkId,
      drinkName: widget.drinkName,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          widget.isEnglish
              ? 'Ratings and comments'
              : 'Avaliações e comentários',
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            RatingStars(rating: average, size: 22),
            const SizedBox(width: 8),
            Text(
              count == 0
                  ? (widget.isEnglish ? 'No ratings yet' : 'Sem avaliações')
                  : '${average.toStringAsFixed(1)} · $count ${widget.isEnglish ? 'ratings' : 'avaliações'}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.isEnglish ? 'Your rating' : 'Sua nota',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                RatingStars(
                  rating: (_rating ?? 0).toDouble(),
                  size: 30,
                  onChanged: (value) => setState(() => _rating = value),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _comment,
                  minLines: 2,
                  maxLines: 4,
                  maxLength: 300,
                  decoration: InputDecoration(
                    labelText: widget.isEnglish
                        ? 'Comment (optional)'
                        : 'Comentário (opcional)',
                    hintText: widget.isEnglish
                        ? 'What did you think of this drink?'
                        : 'O que achou deste drink?',
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                    onPressed: _saving || _rating == null ? null : _save,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.send_outlined, size: 18),
                    label: Text(
                      widget.isEnglish ? 'Send review' : 'Enviar avaliação',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (comments.isEmpty)
          Text(
            widget.isEnglish ? 'No comments yet.' : 'Ainda não há comentários.',
            style: TextStyle(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          )
        else
          ...comments.map(
            (review) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: Padding(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            review['authorName']?.toString() ??
                                (widget.isEnglish ? 'User' : 'Usuário'),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          _dateLabel(review['updatedAt']?.toString()),
                          style: TextStyle(
                            fontSize: 12,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    RatingStars(
                      rating: (review['rating'] as num?)?.toDouble() ?? 0,
                      size: 16,
                    ),
                    const SizedBox(height: 6),
                    Text(review['comment']?.toString() ?? ''),
                  ],
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Escala porções e converte medidas reconhecidas para ml ou oz.
String _formatMeasure(String raw, String unit, int servings) {
  final value = raw.trim();
  if (value.isEmpty) return '';
  final match = RegExp(
    r'^(\d+(?:[.,]\d+)?)\s*(ml|oz)\b(.*)$',
    caseSensitive: false,
  ).firstMatch(value);
  if (match == null) {
    if (servings == 1) return value;
    final number = RegExp(r'^(\d+(?:[.,]\d+)?)(.*)$').firstMatch(value);
    if (number == null) return value;
    final amount =
        (double.tryParse(number.group(1)!.replaceAll(',', '.')) ?? 0) *
        servings;
    return '${_displayNumber(amount)}${number.group(2)}';
  }
  final amount =
      (double.tryParse(match.group(1)!.replaceAll(',', '.')) ?? 0) * servings;
  final sourceUnit = match.group(2)!.toLowerCase();
  final remainder = match.group(3) ?? '';
  final ml = sourceUnit == 'ml' ? amount : amount * 29.5735;
  final oz = sourceUnit == 'oz' ? amount : amount / 29.5735;
  final mlText = '${_displayNumber(ml)} ml';
  final ozText = '${_displayNumber(oz)} oz';
  final converted = switch (unit) {
    'oz' => ozText,
    'both' => '$mlText ($ozText)',
    _ => mlText,
  };
  return '$converted$remainder';
}

String _displayNumber(double value) {
  final rounded = (value * 10).roundToDouble() / 10;
  return rounded == rounded.roundToDouble()
      ? rounded.toInt().toString()
      : rounded.toString();
}

/// Janela de preparo guiado que apresenta uma instrução por etapa.
class _GuidedPreparationDialog extends StatefulWidget {
  const _GuidedPreparationDialog({
    required this.drinkName,
    required this.instructions,
    required this.ingredients,
    required this.isEnglish,
  });

  final String drinkName;
  final String instructions;
  final List<String> ingredients;
  final bool isEnglish;

  @override
  State<_GuidedPreparationDialog> createState() =>
      _GuidedPreparationDialogState();
}

/// Controla a etapa atual do preparo e os comandos de avançar ou voltar.
class _GuidedPreparationDialogState extends State<_GuidedPreparationDialog> {
  int _step = 0;

  List<String> get _steps {
    final instructions = widget.instructions
        .split(RegExp(r'\r?\n'))
        .map(
          (line) =>
              line.trim().replaceFirst(RegExp(r'^(\d+[.)]\s*|[-•]\s*)'), ''),
        )
        .where((line) => line.isNotEmpty)
        .toList();
    return [
      '${widget.isEnglish ? 'Prepare the ingredients:' : 'Separe os ingredientes:'}\n${widget.ingredients.map((item) => '• $item').join('\n')}',
      ...instructions,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    final lastStep = _step == steps.length - 1;
    return Dialog(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 440),
        child: Padding(
          padding: const EdgeInsets.all(22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.local_bar,
                    color: Theme.of(context).colorScheme.primary,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      widget.drinkName,
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: widget.isEnglish ? 'Close' : 'Fechar',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
              Text(
                widget.isEnglish
                    ? 'Guided preparation'
                    : 'Modo de preparo guiado',
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: (_step + 1) / steps.length,
                color: Theme.of(context).colorScheme.primary,
                backgroundColor: Theme.of(
                  context,
                ).colorScheme.primary.withValues(alpha: .18),
              ),
              const SizedBox(height: 8),
              Text(
                widget.isEnglish
                    ? 'Step ${_step + 1} of ${steps.length}'
                    : 'Etapa ${_step + 1} de ${steps.length}',
                style: TextStyle(
                  fontSize: 12,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                constraints: const BoxConstraints(maxHeight: 260),
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: SingleChildScrollView(
                  child: Text(
                    steps[_step],
                    style: const TextStyle(fontSize: 17, height: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _step == 0
                          ? null
                          : () => setState(() => _step--),
                      icon: const Icon(Icons.arrow_back, size: 18),
                      label: Text(
                        widget.isEnglish ? 'Back' : 'Voltar',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: lastStep
                          ? () => Navigator.pop(context)
                          : () => setState(() => _step++),
                      icon: Icon(
                        lastStep ? Icons.check : Icons.arrow_forward,
                        size: 18,
                      ),
                      label: Text(
                        lastStep
                            ? (widget.isEnglish ? 'Finish' : 'Finalizar')
                            : (widget.isEnglish ? 'Next' : 'Próxima'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: wine,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
