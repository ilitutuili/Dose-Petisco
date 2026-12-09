import 'dart:convert';

import 'package:http/http.dart' as http;

/// Página de receitas com os itens retornados e a quantidade total disponível.
class DrinkPage {
  const DrinkPage({required this.drinks, required this.total});
  final List<Map<String, dynamic>> drinks;
  final int total;
}

/// Cliente HTTP da 24cocktails; adapta respostas remotas para os modelos da UI.
/// Erros de rede e status são propagados para o estado fornecer feedback.
class CocktailApi {
  static const _base = '24cocktails.com';
  static const _timeout = Duration(seconds: 40);
  String languageCode = 'pt';

  /// Obtém uma página do catálogo remoto, com categoria/base opcionais.
  Future<DrinkPage> allDrinks({
    int offset = 0,
    int limit = 50,
    String? category,
    String? base,
  }) async {
    final query = <String, String>{
      'lang': languageCode,
      'offset': '$offset',
      'limit': '$limit',
      'cat': ?category,
      'base': ?base,
    };
    final response = await http
        .get(Uri.https(_base, '/api/v1/search', query))
        .timeout(_timeout);
    if (response.statusCode != 200) throw Exception('Catálogo indisponível');
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final records = List<Map<String, dynamic>>.from(data['results'] ?? []);
    return DrinkPage(
      drinks: records.map(_toAppDrink).toList(),
      total: (data['total'] as num?)?.toInt() ?? records.length,
    );
  }

  /// Solicita um drink aleatório, podendo restringir à base sem álcool.
  Future<Map<String, dynamic>> randomDrink({String? base}) async {
    final parameters = <String, String>{'lang': languageCode, 'base': ?base};
    final response = await http
        .get(Uri.https(_base, '/api/v1/random', parameters))
        .timeout(_timeout);
    if (response.statusCode != 200) throw Exception('Sorteio indisponível');
    final source = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    final drink = _toAppDrink(source);
    drink['_detailsLoaded'] = true;
    return drink;
  }

  /// Separa receitas executáveis, faltando um ingrediente, e relacionadas.
  Future<Map<String, dynamic>> drinksByIngredients(
    List<String> ingredients,
  ) async {
    final apiIngredients = ingredients.map(_apiIngredientName).toSet().toList();
    final response = await http
        .get(
          Uri.https(_base, '/api/v1/by-ingredients', {
            'have': apiIngredients.join(','),
            'lang': languageCode,
            'limit': '50',
          }),
        )
        .timeout(_timeout);
    if (response.statusCode != 200) {
      throw Exception('Busca por ingredientes indisponível');
    }
    final data = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
    List<Map<String, dynamic>> readResults(String key) {
      final group = data[key];
      if (group is! Map || group['results'] is! List) return [];
      final results = <Map<String, dynamic>>[];
      for (final entry in (group['results'] as List).whereType<Map>()) {
        final raw = Map<String, dynamic>.from(entry);
        final recipeIngredients = raw['ingredients'];
        // The API may return generic "one away" recommendations for an
        // unknown ingredient. Keep only recipes that actually use something
        // the user selected, so e.g. tomato never suggests an unrelated martini.
        if (recipeIngredients is! List ||
            !_recipeUsesAnySelectedIngredient(
              recipeIngredients,
              apiIngredients,
            )) {
          continue;
        }
        final mapped = _toAppDrink({
          ...raw,
          'ingredients': raw['ingredients'] is List
              ? (raw['ingredients'] as List)
                    .map((name) => {'name': name})
                    .toList()
              : raw['ingredients'],
        });
        final missing = raw['missing'];
        if (missing is Map) {
          mapped['_missingIngredient'] = missing['name']?.toString();
        }
        results.add(mapped);
      }
      return results;
    }

    final related = <Map<String, dynamic>>[];
    final relatedTerms = apiIngredients
        .expand(
          (ingredient) => _relatedIngredients[ingredient] ?? const <String>[],
        )
        .toSet();
    for (final term in relatedTerms) {
      related.addAll(await _searchRelatedIngredient(term));
    }

    return {
      'canMake': readResults('can_make'),
      'oneAway': readResults('one_away'),
      'related': related,
    };
  }

  Future<List<Map<String, dynamic>>> _searchRelatedIngredient(
    String term,
  ) async {
    final found = <Map<String, dynamic>>[];
    final seen = <String>{};
    var offset = 0;
    var total = 0;
    do {
      final response = await http
          .get(
            Uri.https(_base, '/api/v1/search', {
              'q': term,
              'lang': languageCode,
              'limit': '50',
              'offset': '$offset',
            }),
          )
          .timeout(_timeout);
      if (response.statusCode != 200) break;
      final data = Map<String, dynamic>.from(jsonDecode(response.body) as Map);
      total = (data['total'] as num?)?.toInt() ?? 0;
      final records = data['results'];
      if (records is! List || records.isEmpty) break;
      for (final record in records.whereType<Map>()) {
        final raw = Map<String, dynamic>.from(record);
        final id = raw['slug']?.toString() ?? '';
        final rawIngredients = raw['ingredients'];
        if (id.isEmpty || seen.contains(id) || rawIngredients is! List) {
          continue;
        }
        final includesTerm = rawIngredients.any(
          (item) => _normalizeIngredient(
            item.toString(),
          ).contains(_normalizeIngredient(term)),
        );
        if (!includesTerm) continue;
        seen.add(id);
        final drink = _toAppDrink(raw);
        drink['_relatedIngredient'] = term;
        found.add(drink);
      }
      offset += 50;
    } while (offset < total);
    return found;
  }

  /// Filtra falsos positivos quando o servidor sugere um drink genérico.
  bool _recipeUsesAnySelectedIngredient(
    List<dynamic> recipeIngredients,
    List<String> selectedIngredients,
  ) {
    final recipeNames = recipeIngredients
        .map(
          (item) => _normalizeIngredient(_apiIngredientName(item.toString())),
        )
        .toList();
    return selectedIngredients.any((selected) {
      final selectedName = _normalizeIngredient(selected);
      return recipeNames.any(
        (recipeName) =>
            recipeName == selectedName ||
            recipeName.contains(selectedName) ||
            selectedName.contains(recipeName),
      );
    });
  }

  /// Converte rótulos em português e termos preparados para os nomes da API.
  String _apiIngredientName(String input) {
    final normalized = _normalizeIngredient(input);
    final exact = _ingredientAliases[normalized];
    if (exact != null) return exact;
    // Match translated ingredient labels with preparation notes, e.g.
    // "suco de limão (espremido na hora)".
    final aliases = _ingredientAliases.keys.toList()
      ..sort((a, b) => b.length.compareTo(a.length));
    for (final alias in aliases) {
      if (normalized.startsWith('$alias ')) return _ingredientAliases[alias]!;
    }
    return input.trim();
  }

  /// Remove variações de acento e caixa para comparar ingredientes.
  String _normalizeIngredient(String value) {
    const accents = {
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ã': 'a',
      'ä': 'a',
      'é': 'e',
      'è': 'e',
      'ê': 'e',
      'ë': 'e',
      'í': 'i',
      'ì': 'i',
      'î': 'i',
      'ï': 'i',
      'ó': 'o',
      'ò': 'o',
      'ô': 'o',
      'õ': 'o',
      'ö': 'o',
      'ú': 'u',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
    };
    var result = value.toLowerCase().trim();
    for (final entry in accents.entries) {
      result = result.replaceAll(entry.key, entry.value);
    }
    return result
        .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
        .trim()
        .replaceAll(RegExp(r'\s+'), ' ');
  }

  static const Map<String, String> _ingredientAliases = {
    // Destilados e licores
    'gim': 'gin', 'vodca': 'vodka', 'rum': 'rum', 'cachaca': 'cachaca',
    'tequila': 'tequila', 'uisque': 'whiskey',
    'whisky': 'whiskey', 'conhaque': 'brandy', 'brandy': 'brandy',
    'licor': 'liqueur', 'licor de laranja': 'orange liqueur',
    'licor de cafe': 'coffee liqueur',
    'licor de menta': 'mint liqueur', 'licor de pessego': 'peach schnapps',
    'licor de coco': 'coconut liqueur', 'licor de cereja': 'cherry liqueur',
    'vermute': 'vermouth', 'vermute seco': 'dry vermouth',
    'vermute doce': 'sweet vermouth', 'campari': 'campari',
    'aperol': 'aperol', 'triple sec': 'triple sec', 'absinto': 'absinthe',
    // Frutas, sucos e ervas
    'limao': 'lime', 'lima': 'lime', 'limao tahiti': 'lime',
    'limao siciliano': 'lemon', 'limao amarelo': 'lemon',
    'suco de limao': 'lime juice', 'suco de lima': 'lime juice',
    'suco de limao siciliano': 'lemon juice',
    'suco de limao amarelo': 'lemon juice',
    'laranja': 'orange', 'suco de laranja': 'orange juice',
    'casca de laranja': 'orange peel', 'abacaxi': 'pineapple',
    'suco de abacaxi': 'pineapple juice', 'manga': 'mango',
    'suco de manga': 'mango juice', 'morango': 'strawberry',
    'framboesa': 'raspberry', 'amora': 'blackberry', 'mirtilo': 'blueberry',
    'cereja': 'cherry', 'maca': 'apple', 'suco de maca': 'apple juice',
    'melancia': 'watermelon', 'melao': 'melon', 'pessego': 'peach',
    'banana': 'banana', 'uva': 'grape', 'suco de uva': 'grape juice',
    'maracuja': 'passion fruit', 'kiwi': 'kiwi', 'coco': 'coconut',
    'hortela': 'mint', 'menta': 'mint', 'manjericao': 'basil',
    'alecrim': 'rosemary', 'gengibre': 'ginger', 'raiz de gengibre': 'ginger',
    'gengibre fresco': 'ginger', 'gengibre em po': 'ground ginger',
    // Açúcares, xaropes e complementos
    'acucar': 'sugar', 'acucar branco': 'sugar', 'acucar refinado': 'sugar',
    'acucar mascavo': 'brown sugar', 'xarope simples': 'sugar syrup',
    'xarope de acucar': 'sugar syrup', 'calda de acucar': 'sugar syrup',
    'mel': 'honey', 'agave': 'agave syrup', 'xarope de agave': 'agave syrup',
    'grenadine': 'grenadine', 'groselha': 'grenadine',
    'agua': 'water', 'agua com gas': 'soda water',
    'agua tonica': 'tonic water', 'tonica': 'tonic water',
    'refrigerante de cola': 'cola',
    'cola': 'cola',
    'refrigerante de limao': 'lemon-lime soda',
    'soda limonada': 'lemon-lime soda', 'cerveja': 'beer',
    'cerveja de gengibre': 'ginger beer',
    'refrigerante de gengibre': 'ginger beer',
    'espumante': 'sparkling wine', 'champanhe': 'champagne',
    'vinho tinto': 'red wine', 'vinho branco': 'white wine',
    'leite': 'milk', 'leite de coco': 'coconut milk', 'creme de leite': 'cream',
    'cafe': 'coffee', 'cafe expresso': 'espresso', 'cha': 'tea',
    'cha verde': 'green tea', 'chocolate': 'chocolate',
    // Outros itens frequentes
    'gelo': 'ice', 'sal': 'salt', 'pimenta': 'pepper',
    'canela': 'cinnamon', 'noz moscada': 'nutmeg', 'cravo': 'clove',
    'azeitona': 'olive', 'azeitonas': 'olives', 'azeitona verde': 'green olive',
    'pepino': 'cucumber',
    'tomate': 'tomato',
    'molho ingles': 'worcestershire sauce',
    'molho de pimenta': 'hot sauce', 'clara de ovo': 'egg white',
    'ovo': 'egg', 'creme de coco': 'cream of coconut',
  };

  static const Map<String, List<String>> _relatedIngredients = {
    'ginger': ['ginger beer', 'ginger ale'],
  };

  Future<List<Map<String, dynamic>>> searchDrinks({
    String query = '',
    String? category,
    String? base,
  }) async => (await searchDrinkPage(
    query: query,
    category: category,
    base: base,
  )).drinks;

  /// Pesquisa drinks e devolve resultados mais contagem para a paginação.
  Future<DrinkPage> searchDrinkPage({
    String query = '',
    String? category,
    String? base,
  }) async {
    final parameters = <String, String>{
      'q': query,
      'lang': languageCode,
      'limit': '50',
      'offset': '0',
      'cat': ?category,
      'base': ?base,
    };
    final response = await http
        .get(Uri.https(_base, '/api/v1/search', parameters))
        .timeout(_timeout);
    if (response.statusCode != 200) throw Exception('Busca indisponível');
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return DrinkPage(
      drinks: List<Map<String, dynamic>>.from(
        data['results'] ?? [],
      ).map(_toAppDrink).toList(),
      total: (data['total'] as num?)?.toInt() ?? 0,
    );
  }

  /// Resolve um nome popular para o registro canônico retornado pela API.
  Future<Map<String, dynamic>?> findDrinkByName(String name) async {
    final matches = await searchDrinks(query: name);
    final normalized = _normalizeName(name);
    for (final drink in matches) {
      if (_normalizeName(drink['strDrink']?.toString() ?? '') == normalized) {
        return drink;
      }
    }
    return matches.isEmpty ? null : matches.first;
  }

  /// Obtém a receita completa identificada pelo slug fornecido pela API.
  Future<Map<String, dynamic>> drinkDetails(String slug) async {
    final response = await http
        .get(Uri.https(_base, '/api/v1/recipe/$slug', {'lang': languageCode}))
        .timeout(_timeout);
    if (response.statusCode != 200) throw Exception('Receita indisponível');
    return _toAppDrink(
      Map<String, dynamic>.from(jsonDecode(response.body) as Map),
    );
  }

  /// Mapeia campos da API para as chaves usadas pelas telas Flutter.
  Map<String, dynamic> _toAppDrink(Map<String, dynamic> source) {
    final ingredients = source['ingredients'];
    final categories = (source['categories'] as List?) ?? const <dynamic>[];
    final result = <String, dynamic>{
      'idDrink': source['slug']?.toString() ?? '',
      'strDrink': source['name']?.toString() ?? 'Drink',
      'strDrinkThumb': source['photo']?.toString() ?? '',
      'strCategory': categories.map(_categoryLabel).join(', '),
      'categories': categories,
      'base': _translateTerm(source['base']?.toString() ?? ''),
      'prepMinutes': source['prep_minutes'],
      'strAlcoholic': ((source['abv'] as num?) ?? 0) == 0
          ? (languageCode == 'en' ? 'Non-alcoholic' : 'Sem álcool')
          : (languageCode == 'en' ? 'Alcoholic' : 'Alcoólico'),
      'strGlass': _translateTerm(source['glass']?.toString() ?? ''),
      'strInstructions': source['steps'] is List
          ? (source['steps'] as List).join('\n')
          : '',
      'description': source['description']?.toString() ?? '',
      'method': _translateTerm(source['method']?.toString() ?? ''),
      'garnish': _translateTerm(source['garnish']?.toString() ?? ''),
      'ice': _translateTerm(source['ice']?.toString() ?? ''),
      'abv': source['abv'],
      'recipeUrl': source['url']?.toString() ?? '',
      'attribution': source['attribution']?.toString() ?? '24cocktails.com',
    };
    if (ingredients is List) {
      for (var index = 0; index < ingredients.length; index++) {
        final ingredient = ingredients[index];
        if (ingredient is Map) {
          result['strIngredient${index + 1}'] = _translateTerm(
            ingredient['name']?.toString() ?? '',
          );
          result['strMeasure${index + 1}'] =
              ingredient['amount']?.toString() ?? '';
        } else {
          result['strIngredient${index + 1}'] = ingredient.toString();
          result['strMeasure${index + 1}'] = '';
        }
      }
    }
    return result;
  }

  /// Localiza rótulos de categoria sem alterar o valor original da resposta.
  String _categoryLabel(dynamic category) {
    final value = category.toString().replaceAll('_', ' ');
    if (languageCode == 'en') {
      return value
          .split(' ')
          .map(
            (word) => word.isEmpty
                ? word
                : '${word[0].toUpperCase()}${word.substring(1)}',
          )
          .join(' ');
    }
    const translations = {
      'classic': 'Clássico',
      'long': 'Longo',
      'strong': 'Forte',
      'summer': 'Refrescante',
      'quick': 'Rápido',
      'sour': 'Cítrico',
      'tiki': 'Tropical',
      'non alcoholic': 'Sem álcool',
      'aperitivo': 'Aperitivo',
      'low abv': 'Baixo teor alcoólico',
      'hot': 'Quente',
      'frozen': 'Frozen',
      'creamy': 'Cremoso',
      'dairy': 'Com laticínios',
      'shots': 'Dose',
      'beer': 'Cerveja',
      'tea': 'Chá',
      'wine': 'Vinho',
      'fruit': 'Frutado',
    };
    return translations[value.toLowerCase()] ?? value;
  }

  /// Traduz termos frequentes de ingredientes, preparo, gelo e copos.
  String _translateTerm(String value) {
    if (value.isEmpty) return value;
    final key = _normalizeIngredient(value);
    const portuguese = {
      'gin': 'gim',
      'vodka': 'vodca',
      'rum': 'rum',
      'whiskey': 'uísque',
      'whisky': 'uísque',
      'tequila': 'tequila',
      'brandy': 'conhaque',
      'cachaca': 'cachaça',
      'shake': 'Batido',
      'shaken': 'Batido',
      'stir': 'Mexido',
      'stirred': 'Mexido',
      'build': 'Montado no copo',
      'blend': 'Bater no liquidificador',
      'blended': 'Batido no liquidificador',
      'muddle': 'Macerado',
      'muddled': 'Macerado',
      'layer': 'Em camadas',
      'rocks': 'Copo baixo',
      'highball': 'Copo alto',
      'coupe': 'Taça coupe',
      'shot': 'Copo de dose',
      'copper mug': 'Caneca de cobre',
      'cocktail glass': 'Taça de coquetel',
      'wine glass': 'Taça de vinho',
      'crushed ice': 'Gelo triturado',
      'ice cubes': 'Cubos de gelo',
      'cubes': 'Cubos de gelo',
      'lemon': 'Limão-siciliano',
      'lime': 'Limão',
      'orange': 'Laranja',
      'mint': 'Hortelã',
      'cherry': 'Cereja',
      'orange peel': 'Casca de laranja',
      'soda': 'Água com gás',
      'soda water': 'Água com gás',
      'tonic water': 'Água tônica',
      'sugar syrup': 'Xarope simples',
      'sweet vermouth': 'Vermute tinto',
      'dry vermouth': 'Vermute seco',
      'vermouth': 'Vermute',
      'cinnamon': 'Canela',
      'salt': 'Sal',
      'ginger': 'Gengibre',
      'ginger beer': 'Cerveja de gengibre',
      'ginger ale': 'Refrigerante de gengibre',
      'tomato': 'Tomate',
      'tomato juice': 'Suco de tomate',
      'lime juice': 'Suco de limão',
      'lemon juice': 'Suco de limão-siciliano',
      'sugar': 'Açúcar',
      'simple syrup': 'Xarope simples',
      'honey': 'Mel',
      'olive': 'Azeitona',
      'olives': 'Azeitonas',
      'cucumber': 'Pepino',
      'egg white': 'Clara de ovo',
      'coffee': 'Café',
      'espresso': 'Café expresso',
      'cola': 'Refrigerante de cola',
      'bitters': 'Bitter',
      'angostura bitters': 'Bitter Angostura',
      'pineapple juice': 'Suco de abacaxi',
      'orange juice': 'Suco de laranja',
      'apple juice': 'Suco de maçã',
      'cranberry juice': 'Suco de cranberry',
      'grenadine': 'Xarope de grenadine',
      'cream': 'Creme de leite',
      'coconut cream': 'Creme de coco',
      'sparkling wine': 'Vinho espumante',
      'champagne': 'Champanhe',
      'beer': 'Cerveja',
      'fresh fruit': 'Fruta fresca',
      'lime wedge': 'Gomo de limão',
      'lemon wedge': 'Gomo de limão-siciliano',
      'mint sprig': 'Raminho de hortelã',
      'orange twist': 'Casca de laranja',
      'lemon twist': 'Casca de limão',
      'lime peel': 'Casca de limão',
      'lemon slice': 'Fatia de limão-siciliano',
      'lime slice': 'Fatia de limão',
      'fresh lime juice': 'Suco de limão fresco',
      'fresh lemon juice': 'Suco de limão-siciliano fresco',
    };
    const english = {
      'gim': 'Gin',
      'vodca': 'Vodka',
      'uisque': 'Whiskey',
      'conhaque': 'Brandy',
      'cachaca': 'Cachaça',
      'batido': 'Shaken',
      'mexido': 'Stirred',
      'montado no copo': 'Built in glass',
      'bater no liquidificador': 'Blended',
      'macerado': 'Muddled',
      'em camadas': 'Layered',
      'copo baixo': 'Rocks glass',
      'copo alto': 'Highball glass',
      'taca coupe': 'Coupe',
      'copo de dose': 'Shot glass',
      'caneca de cobre': 'Copper mug',
      'taca de coquetel': 'Cocktail glass',
      'taca de vinho': 'Wine glass',
      'gelo triturado': 'Crushed ice',
      'cubos de gelo': 'Ice cubes',
      'limao siciliano': 'Lemon',
      'limao': 'Lime',
      'laranja': 'Orange',
      'hortela': 'Mint',
      'cereja': 'Cherry',
      'casca de laranja': 'Orange peel',
      'casca de limao': 'Lemon twist',
      'xarope simples': 'Simple syrup',
      'vermute tinto': 'Sweet vermouth',
      'vermute seco': 'Dry vermouth',
      'vermute': 'Vermouth',
      'canela': 'Cinnamon',
      'sal': 'Salt',
      'gengibre': 'Ginger',
      'cerveja de gengibre': 'Ginger beer',
      'refrigerante de gengibre': 'Ginger ale',
      'tomate': 'Tomato',
      'suco de tomate': 'Tomato juice',
      'suco de limao': 'Lime juice',
      'suco de limao siciliano': 'Lemon juice',
      'acucar': 'Sugar',
      'mel': 'Honey',
      'azeitona': 'Olive',
      'azeitonas': 'Olives',
      'pepino': 'Cucumber',
      'clara de ovo': 'Egg white',
      'cafe': 'Coffee',
      'cafe expresso': 'Espresso',
      'refrigerante de cola': 'Cola',
      'bitter': 'Bitters',
      'bitter angostura': 'Angostura bitters',
      'agua com gas': 'Soda water',
      'agua tonica': 'Tonic water',
      'suco de abacaxi': 'Pineapple juice',
      'suco de laranja': 'Orange juice',
      'suco de maca': 'Apple juice',
      'suco de cranberry': 'Cranberry juice',
      'xarope de grenadine': 'Grenadine',
      'creme de leite': 'Cream',
      'creme de coco': 'Coconut cream',
      'vinho espumante': 'Sparkling wine',
      'champanhe': 'Champagne',
      'cerveja': 'Beer',
      'fruta fresca': 'Fresh fruit',
      'gomo de limao': 'Lime wedge',
      'gomo de limao siciliano': 'Lemon wedge',
      'raminho de hortela': 'Mint sprig',
      'fatia de limao': 'Lime slice',
      'fatia de limao siciliano': 'Lemon slice',
      'suco de limao fresco': 'Fresh lime juice',
      'suco de limao siciliano fresco': 'Fresh lemon juice',
    };
    if (value.contains(',')) {
      return value
          .split(',')
          .map((part) => _translateTerm(part.trim()))
          .join(', ');
    }
    if (languageCode == 'en') return english[key] ?? value;
    return portuguese[key] ?? value;
  }

  String _normalizeName(String value) => value
      .toLowerCase()
      .replaceAll('&', 'and')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
}
