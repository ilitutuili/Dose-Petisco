import 'package:flutter/material.dart';

import '../modelos/usuario_app.dart';
import '../modelos/item_favorito.dart';
import '../dados/nomes_drinks_populares.dart';
import '../servicos/api_coqueteis.dart';
import '../servicos/armazenamento_local.dart';

/// Estado global observado pelas telas via Provider e coordenador dos serviços.
/// Também centraliza filtros, paginação, autenticação e ciclo anual do drink diário.
class AppState extends ChangeNotifier {
  AppState({LocalStore? store, CocktailApi? api})
    : store = store ?? LocalStore(),
      api = api ?? CocktailApi();

  final LocalStore store;
  final CocktailApi api;
  AppUser? user;
  List<Map<String, dynamic>> drinks = [];
  List<Map<String, dynamic>> popularDrinks = [];
  int totalDrinkCount = 0;
  List<FavoriteItem> saved = [];
  Map<String, List<Map<String, dynamic>>> drinkReviews = {};
  bool _reviewsLoaded = false;
  bool loading = false;
  bool loadingMore = false;
  String? error;
  int tab = 0;
  int _searchRequest = 0;
  String? selectedExploreFilter;
  String? _exploreCategory;
  String? _exploreBase;
  String themePreference = 'system';
  String languageCode = 'pt';
  bool nonAlcoholicOnly = false;
  String measurementUnit = 'ml';
  int servings = 1;
  double textScale = 1;
  bool reduceMotion = false;
  String _lastExploreQuery = '';

  /// Converte a opção salva em um modo de tema reconhecido pelo MaterialApp.
  ThemeMode get themeMode => switch (themePreference) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  bool get isEnglish => languageCode == 'en';
  bool _isNonAlcoholic(Map<String, dynamic> drink) =>
      (drink['abv'] as num?) == 0 ||
      drink['base']?.toString() == 'na' ||
      drink['strAlcoholic']?.toString() ==
          (isEnglish ? 'Non-alcoholic' : 'Sem álcool');

  List<Map<String, dynamic>> get visiblePopularDrinks => !nonAlcoholicOnly
      ? popularDrinks
      : popularDrinks.where(_isNonAlcoholic).toList();
  Map<String, dynamic>? drinkOfDay;
  String? drinkOfDayDate;
  String? drinkOfDayError;
  bool loadingDrinkOfDay = false;
  int drinksDrawnThisYear = 0;
  final List<String> homeIngredients = [];
  List<Map<String, dynamic>> homeDrinks = [];
  List<Map<String, dynamic>> almostHomeDrinks = [];
  List<Map<String, dynamic>> relatedHomeDrinks = [];
  bool loadingHomeDrinks = false;
  String? homeDrinksError;

  /// Carrega opções persistidas e mantém a API usando o mesmo idioma da interface.
  Future<void> loadSettings() async {
    final settings = await store.settings();
    themePreference = settings['theme'] as String? ?? themePreference;
    languageCode = settings['language'] as String? ?? languageCode;
    nonAlcoholicOnly = settings['nonAlcoholicOnly'] as bool? ?? false;
    measurementUnit = settings['measurementUnit'] as String? ?? 'ml';
    servings = (settings['servings'] as num?)?.toInt() ?? 1;
    textScale = (settings['textScale'] as num?)?.toDouble() ?? 1;
    reduceMotion = settings['reduceMotion'] as bool? ?? false;
    api.languageCode = languageCode;
    notifyListeners();
  }

  Future<void> _saveSettings() => store.saveSettings({
    'theme': themePreference,
    'language': languageCode,
    'nonAlcoholicOnly': nonAlcoholicOnly,
    'measurementUnit': measurementUnit,
    'servings': servings,
    'textScale': textScale,
    'reduceMotion': reduceMotion,
  });

  Future<void> setThemePreference(String value) async {
    themePreference = value;
    await _saveSettings();
    notifyListeners();
  }

  /// Atualiza o idioma e tenta recarregar conteúdo remoto já visível no app.
  Future<void> setLanguageCode(String value) async {
    if (languageCode == value) return;
    languageCode = value;
    api.languageCode = value;
    await _saveSettings();
    notifyListeners();
    await loadDrinks(query: _lastExploreQuery);
    try {
      final firstPage = await api.allDrinks(limit: 50);
      _buildPopularDrinks(source: firstPage.drinks);
      notifyListeners();
    } catch (_) {}
    if (homeIngredients.isNotEmpty) await findHomeDrinks();
    final daily = drinkOfDay;
    if (daily != null && daily['idDrink'] != null) {
      try {
        final translated = await api.drinkDetails(daily['idDrink'].toString());
        translated['_detailsLoaded'] = true;
        drinkOfDay = translated;
        final currentUser = user;
        if (currentUser != null && drinkOfDayDate != null) {
          final history = await store.drinkDayHistory(
            currentUser.email,
            DateTime.now().year,
          );
          await store.saveDrinkDayHistory(currentUser.email, {
            ...history,
            'drink': translated,
          });
        }
        notifyListeners();
      } catch (_) {}
    }
  }

  Future<void> setNonAlcoholicOnly(bool value) async {
    nonAlcoholicOnly = value;
    await _saveSettings();
    notifyListeners();
    await loadDrinks(query: _lastExploreQuery);
    if (value && drinkOfDay != null && !_isNonAlcoholic(drinkOfDay!)) {
      await drawAnotherDrinkOfDay();
    }
  }

  Future<void> setMeasurementUnit(String value) async {
    measurementUnit = value;
    await _saveSettings();
    notifyListeners();
  }

  Future<void> setServings(int value) async {
    servings = value.clamp(1, 12).toInt();
    await _saveSettings();
    notifyListeners();
  }

  Future<void> setTextScale(double value) async {
    textScale = value.clamp(.9, 1.4).toDouble();
    await _saveSettings();
    notifyListeners();
  }

  Future<void> setReduceMotion(bool value) async {
    reduceMotion = value;
    await _saveSettings();
    notifyListeners();
  }

  Future<String?> changeAccountName(String name) async {
    final currentUser = user;
    if (currentUser == null) return 'Conta não encontrada.';
    final cleanName = name.trim();
    if (cleanName.isEmpty) return 'Informe um nome válido.';
    final result = await store.updateUserName(currentUser.email, cleanName);
    if (result == null) {
      user = AppUser(
        name: cleanName,
        email: currentUser.email,
        passwordHash: currentUser.passwordHash,
      );
      notifyListeners();
    }
    if (isEnglish && result != null) {
      return result == 'Conta não encontrada.'
          ? 'Account not found.'
          : 'Enter a valid name.';
    }
    return result;
  }

  Future<String?> changeAccountPassword(String current, String next) async {
    final currentUser = user;
    if (currentUser == null) return 'Conta não encontrada.';
    if (next.length < 6) {
      return isEnglish
          ? 'The new password must have at least 6 characters.'
          : 'A nova senha deve ter pelo menos 6 caracteres.';
    }
    final result = await store.updatePassword(currentUser.email, current, next);
    if (isEnglish && result != null) {
      return result == 'A senha atual está incorreta.'
          ? 'The current password is incorrect.'
          : 'Account not found.';
    }
    return result;
  }

  /// Consulta receitas completas, faltando um item, e sugestões relacionadas.
  Future<void> findHomeDrinks() async {
    if (homeIngredients.isEmpty || loadingHomeDrinks) return;
    loadingHomeDrinks = true;
    homeDrinksError = null;
    notifyListeners();
    try {
      final result = await api.drinksByIngredients(homeIngredients);
      homeDrinks = List<Map<String, dynamic>>.from(result['canMake'] as List);
      almostHomeDrinks = List<Map<String, dynamic>>.from(
        result['oneAway'] as List,
      );
      if (nonAlcoholicOnly) {
        homeDrinks = homeDrinks.where(_isNonAlcoholic).toList();
        almostHomeDrinks = almostHomeDrinks.where(_isNonAlcoholic).toList();
      }
      final exactIds = {
        ...homeDrinks.map((drink) => drink['idDrink']?.toString()),
        ...almostHomeDrinks.map((drink) => drink['idDrink']?.toString()),
      };
      final seenRelated = <String>{...exactIds.whereType<String>()};
      relatedHomeDrinks =
          List<Map<String, dynamic>>.from(result['related'] as List)
              .where((drink) => !nonAlcoholicOnly || _isNonAlcoholic(drink))
              .where(
                (drink) => seenRelated.add(drink['idDrink']?.toString() ?? ''),
              )
              .toList();
    } catch (_) {
      homeDrinksError = isEnglish
          ? 'Could not search recipes. Check your connection and try again.'
          : 'Não foi possível buscar receitas agora. Confira sua conexão e tente novamente.';
    }
    loadingHomeDrinks = false;
    notifyListeners();
  }

  void addHomeIngredient(String ingredient) {
    final value = ingredient.trim();
    if (value.isEmpty ||
        homeIngredients.any(
          (item) => _normalizeName(item) == _normalizeName(value),
        )) {
      return;
    }
    homeIngredients.add(value);
    homeDrinks = [];
    almostHomeDrinks = [];
    relatedHomeDrinks = [];
    notifyListeners();
  }

  void removeHomeIngredient(String ingredient) {
    homeIngredients.remove(ingredient);
    homeDrinks = [];
    almostHomeDrinks = [];
    relatedHomeDrinks = [];
    notifyListeners();
  }

  /// Mantém o sorteio do dia por usuário; cria um novo se ainda não houver registro.
  Future<void> loadDrinkOfDay() async {
    final currentUser = user;
    if (currentUser == null || loadingDrinkOfDay) return;
    loadingDrinkOfDay = true;
    drinkOfDayError = null;
    notifyListeners();
    try {
      final now = DateTime.now();
      final year = now.year;
      final today = _dateKey(now);
      final history = await store.drinkDayHistory(currentUser.email, year);
      final usedIds = List<String>.from(history['usedIds'] as List? ?? []);
      final savedDrink = history['drink'];
      if (history['date'] == today &&
          savedDrink is Map &&
          (!nonAlcoholicOnly ||
              _isNonAlcoholic(Map<String, dynamic>.from(savedDrink)))) {
        drinkOfDay = Map<String, dynamic>.from(savedDrink);
        drinkOfDayDate = today;
        drinksDrawnThisYear = usedIds.length;
      } else {
        await _drawDrinkOfDay(currentUser.email, year, today, usedIds);
      }
    } catch (_) {
      drinkOfDayError = isEnglish
          ? 'Could not pick a drink. Check your connection and try again.'
          : 'Não foi possível sortear um drink. Confira sua conexão e tente novamente.';
    }
    loadingDrinkOfDay = false;
    notifyListeners();
  }

  Future<void> drawAnotherDrinkOfDay() async {
    final currentUser = user;
    if (currentUser == null || loadingDrinkOfDay) return;
    loadingDrinkOfDay = true;
    drinkOfDayError = null;
    notifyListeners();
    try {
      final now = DateTime.now();
      final year = now.year;
      final today = _dateKey(now);
      final history = await store.drinkDayHistory(currentUser.email, year);
      final usedIds = List<String>.from(history['usedIds'] as List? ?? []);
      await _drawDrinkOfDay(currentUser.email, year, today, usedIds);
    } catch (exception) {
      drinkOfDayError = exception.toString().replaceFirst('Exception: ', '');
    }
    loadingDrinkOfDay = false;
    notifyListeners();
  }

  /// Evita repetir IDs no histórico anual e persiste o resultado por conta.
  Future<void> _drawDrinkOfDay(
    String email,
    int year,
    String date,
    List<String> usedIds,
  ) async {
    final daysThisYear = DateTime(year + 1).difference(DateTime(year)).inDays;
    if (usedIds.length >= daysThisYear) {
      throw Exception('Você já sorteou todos os drinks deste ciclo anual.');
    }

    Map<String, dynamic>? selected;
    for (var attempt = 0; attempt < 30; attempt++) {
      final candidate = await api.randomDrink(
        base: nonAlcoholicOnly ? 'na' : null,
      );
      final id = candidate['idDrink']?.toString() ?? '';
      if (id.isNotEmpty && !usedIds.contains(id)) {
        selected = candidate;
        usedIds.add(id);
        break;
      }
    }
    if (selected == null) {
      throw Exception(
        'Não encontrei um drink novo no sorteio. Tente novamente.',
      );
    }

    drinkOfDay = selected;
    drinkOfDayDate = date;
    drinksDrawnThisYear = usedIds.length;
    await store.saveDrinkDayHistory(email, {
      'year': year,
      'date': date,
      'drink': selected,
      'usedIds': usedIds,
    });
  }

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';

  /// Recarrega preferências, avaliações e a sessão local após abrir o app.
  Future<void> restoreSession() async {
    await loadSettings();
    await loadDrinkReviews();
    final email = await store.sessionEmail();
    if (email != null) {
      user = await store.userForEmail(email);
      if (user != null) await loadFavorites();
      notifyListeners();
    }
  }

  /// Registra se solicitado, autentica localmente e carrega os dados do usuário.
  Future<String?> authenticate(
    String email,
    String password, {
    String? name,
  }) async {
    final cleanEmail = email.trim().toLowerCase();
    if (name != null) {
      final error = await store.register(name.trim(), cleanEmail, password);
      if (error != null) {
        return isEnglish ? 'This email is already registered.' : error;
      }
    }
    final found = await store.login(cleanEmail, password);
    if (found == null) {
      return isEnglish
          ? 'Incorrect email or password.'
          : 'E-mail ou senha incorretos.';
    }
    user = found;
    await store.saveSession(cleanEmail);
    await loadFavorites();
    notifyListeners();
    return null;
  }

  Future<void> logout() async {
    await store.clearSession();
    user = null;
    saved = [];
    tab = 0;
    notifyListeners();
  }

  /// Atualiza resultados da busca sem permitir que respostas antigas sobrescrevam a nova.
  Future<void> loadDrinks({String query = ''}) async {
    _lastExploreQuery = query;
    final request = ++_searchRequest;
    loading = true;
    error = null;
    notifyListeners();
    try {
      if (selectedExploreFilter == 'best_rated') {
        drinkReviews = await store.drinkReviews();
        _reviewsLoaded = true;
        if (request != _searchRequest) return;
        drinks = await _loadReviewedDrinks(query);
        if (request != _searchRequest) return;
        drinks.sort(_compareExploreDrinks);
        totalDrinkCount = drinks.length;
      } else {
        final result = await api.searchDrinkPage(
          query: query,
          category: _exploreCategory,
          base: _exploreBase ?? (nonAlcoholicOnly ? 'na' : null),
        );
        if (request != _searchRequest) return;
        drinks = result.drinks.toList()..sort(_compareExploreDrinks);
        totalDrinkCount = result.total;
      }
    } catch (_) {
      if (request != _searchRequest) return;
      error = isEnglish
          ? 'Could not load drinks. Check your connection and try again.'
          : 'Não foi possível carregar os drinks. Confira sua conexão e tente novamente.';
      drinks = [];
    }
    if (request != _searchRequest) return;
    loading = false;
    notifyListeners();
  }

  Future<List<Map<String, dynamic>>> _loadReviewedDrinks(String query) async {
    final normalizedQuery = _normalizeName(query);
    final reviewed =
        drinkReviews.entries
            .where((entry) => entry.key.isNotEmpty && entry.value.isNotEmpty)
            .toList()
          ..sort((a, b) {
            final byRating = averageRating(
              b.key,
            ).compareTo(averageRating(a.key));
            return byRating != 0 ? byRating : a.key.compareTo(b.key);
          });

    final results = await Future.wait(
      reviewed.take(50).map((entry) async {
        try {
          final drink = await api.drinkDetails(entry.key);
          drink['_detailsLoaded'] = true;
          return drink;
        } catch (_) {
          final savedName = entry.value.first['drinkName']?.toString();
          final fallbackName = savedName?.isNotEmpty == true
              ? savedName!
              : entry.key
                    .replaceAll(RegExp(r'[_-]+'), ' ')
                    .split(' ')
                    .map(
                      (word) => word.isEmpty
                          ? word
                          : '${word[0].toUpperCase()}${word.substring(1)}',
                    )
                    .join(' ');
          return {
            'idDrink': entry.key,
            'strDrink': fallbackName,
            'strDrinkThumb': '',
          };
        }
      }),
    );

    return results
        .where(
          (drink) =>
              (normalizedQuery.isEmpty ||
                  _normalizeName(
                    drink['strDrink']?.toString() ?? '',
                  ).contains(normalizedQuery)) &&
              (!nonAlcoholicOnly || _isNonAlcoholic(drink)),
        )
        .toList();
  }

  void selectExploreFilter(String? filter, {String query = ''}) {
    selectedExploreFilter = filter;
    _exploreCategory = null;
    _exploreBase = null;
    switch (filter) {
      case 'refreshing':
        _exploreCategory = 'summer';
        break;
      case 'non_alcoholic':
        _exploreBase = 'na';
        break;
      case 'easy':
        _exploreCategory = 'quick';
        break;
      case 'aperitif':
        _exploreCategory = 'aperitivo';
        break;
      case 'classic':
        _exploreCategory = 'classic';
        break;
      case 'citrus':
        _exploreCategory = 'sour';
        break;
      case 'tropical':
        _exploreCategory = 'tiki';
        break;
      case 'strong':
        _exploreCategory = 'strong';
        break;
      case 'low_abv':
        _exploreCategory = 'low abv';
        break;
      case 'frozen':
        _exploreCategory = 'frozen';
        break;
      case 'creamy':
        _exploreCategory = 'creamy';
        break;
      case 'hot':
        _exploreCategory = 'hot';
        break;
      case 'fruity':
        _exploreCategory = 'fruit';
        break;
      case 'best_rated':
        break;
    }
    loadDrinks(query: query);
  }

  /// Reinicia busca/filtros e solicita a primeira página do catálogo remoto.
  Future<void> loadAllDrinks() async {
    _lastExploreQuery = '';
    selectedExploreFilter = null;
    _exploreCategory = null;
    _exploreBase = null;
    _searchRequest++;
    loading = true;
    loadingMore = false;
    error = null;
    notifyListeners();
    try {
      final page = await api.allDrinks(
        offset: 0,
        limit: 50,
        category: _exploreCategory,
        base: _exploreBase ?? (nonAlcoholicOnly ? 'na' : null),
      );
      totalDrinkCount = page.total;
      drinks = page.drinks.toList()..sort(_compareDrinks);
      _buildPopularDrinks();
      if (drinks.isEmpty) {
        error = isEnglish
            ? 'Could not load drinks. Check your connection and try again.'
            : 'Não foi possível carregar os drinks. Confira sua conexão e tente novamente.';
      }
    } catch (_) {
      error = isEnglish
          ? 'Could not load drinks. Check your connection and try again.'
          : 'Não foi possível carregar os drinks. Confira sua conexão e tente novamente.';
    }
    loading = false;
    notifyListeners();
  }

  /// Acrescenta uma página do catálogo sem duplicar IDs já carregados.
  Future<void> loadMoreDrinks() async {
    if (loadingMore || loading || drinks.length >= totalDrinkCount) return;
    loadingMore = true;
    error = null;
    notifyListeners();
    try {
      final offset = drinks.length;
      final page = await api.allDrinks(
        offset: offset,
        limit: 50,
        category: _exploreCategory,
        base: _exploreBase ?? (nonAlcoholicOnly ? 'na' : null),
      );
      final existing = drinks
          .map((drink) => drink['idDrink'].toString())
          .toSet();
      drinks = [
        ...drinks,
        ...page.drinks.where(
          (drink) => !existing.contains(drink['idDrink'].toString()),
        ),
      ]..sort(_compareExploreDrinks);
      totalDrinkCount = page.total;
      _buildPopularDrinks();
    } catch (_) {
      error = isEnglish
          ? 'Could not load more drinks right now.'
          : 'Não foi possível carregar mais drinks agora.';
    }
    loadingMore = false;
    notifyListeners();
  }

  int _compareDrinks(Map<String, dynamic> a, Map<String, dynamic> b) =>
      (a['strDrink'] as String? ?? '').toLowerCase().compareTo(
        (b['strDrink'] as String? ?? '').toLowerCase(),
      );

  int _compareExploreDrinks(Map<String, dynamic> a, Map<String, dynamic> b) {
    if (selectedExploreFilter == 'best_rated') {
      final ratingOrder =
          averageRating(
            drinkId(b),
            drinkName: b['strDrink']?.toString(),
          ).compareTo(
            averageRating(drinkId(a), drinkName: a['strDrink']?.toString()),
          );
      if (ratingOrder != 0) return ratingOrder;
    }
    return _compareDrinks(a, b);
  }

  List<Map<String, dynamic>> get exploreDrinks {
    final result = drinks.toList()..sort(_compareExploreDrinks);
    return result;
  }

  /// Combina o ranking local com dados da API e marca nomes ainda não resolvidos.
  void _buildPopularDrinks({List<Map<String, dynamic>>? source}) {
    final byName = <String, Map<String, dynamic>>{};
    for (final drink in source ?? drinks) {
      final name = drink['strDrink'] as String?;
      if (name != null) byName[_normalizeName(name)] = drink;
    }
    popularDrinks = List.generate(popularDrinkNames.length, (index) {
      final name = popularDrinkNames[index];
      final found = byName[_normalizeName(name)];
      return {
        ...?found,
        'idDrink': found?['idDrink']?.toString() ?? 'popular_${index + 1}',
        'strDrink': name,
        if (found == null) 'strDrinkThumb': '',
        '_popularRank': index + 1,
        '_needsNameLookup': found == null,
      };
    });
  }

  /// Padroniza nomes para buscas e correspondências independentes de acentos.
  String _normalizeName(String value) {
    const replacements = {
      'á': 'a',
      'à': 'a',
      'â': 'a',
      'ä': 'a',
      'ã': 'a',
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
      'ö': 'o',
      'õ': 'o',
      'ú': 'u',
      'ù': 'u',
      'û': 'u',
      'ü': 'u',
      'ç': 'c',
    };
    var normalized = value.toLowerCase();
    for (final entry in replacements.entries) {
      normalized = normalized.replaceAll(entry.key, entry.value);
    }
    return normalized.replaceAll(RegExp(r'[^a-z0-9]'), '');
  }

  /// Sincroniza a coleção visível com os favoritos da conta ativa.
  Future<void> loadFavorites() async {
    if (user == null) return;
    saved = await store.favorites(user!.email);
    notifyListeners();
  }

  bool isSaved(String id, {String kind = 'drink'}) =>
      saved.any((item) => item.id == id && item.kind == kind);

  String drinkId(Map<String, dynamic> item) {
    final id = item['idDrink']?.toString().trim() ?? '';
    return id.isNotEmpty
        ? id
        : _normalizeName(item['strDrink']?.toString() ?? 'drink');
  }

  /// Lê as avaliações do armazenamento uma vez e as mantém em memória.
  Future<void> loadDrinkReviews() async {
    if (_reviewsLoaded) return;
    try {
      drinkReviews = await store.drinkReviews();
      _reviewsLoaded = true;
    } catch (_) {
      return;
    }
    notifyListeners();
  }

  /// Procura pelo ID original e recorre ao nome normalizado em dados legados.
  List<Map<String, dynamic>> reviewsForDrink(String id, {String? drinkName}) {
    final exact = drinkReviews[id];
    if (exact != null) return exact;
    final normalizedIds = {
      _normalizeName(id),
      if (drinkName != null) _normalizeName(drinkName),
    };
    for (final entry in drinkReviews.entries) {
      if (normalizedIds.contains(_normalizeName(entry.key)) ||
          (drinkName != null &&
              entry.value.any(
                (review) =>
                    _normalizeName(review['drinkName']?.toString() ?? '') ==
                    _normalizeName(drinkName),
              ))) {
        return entry.value;
      }
    }
    return const [];
  }

  int reviewCount(String id, {String? drinkName}) =>
      reviewsForDrink(id, drinkName: drinkName).length;

  double averageRating(String id, {String? drinkName}) {
    final reviews = reviewsForDrink(id, drinkName: drinkName);
    if (reviews.isEmpty) return 0;
    final total = reviews.fold<int>(
      0,
      (sum, review) => sum + ((review['rating'] as num?)?.toInt() ?? 0),
    );
    return total / reviews.length;
  }

  Map<String, dynamic>? reviewByCurrentUser(String id, {String? drinkName}) {
    final email = user?.email.toLowerCase();
    if (email == null) return null;
    for (final review in reviewsForDrink(id, drinkName: drinkName)) {
      if (review['authorEmail']?.toString().toLowerCase() == email) {
        return review;
      }
    }
    return null;
  }

  /// Persiste a avaliação e recalcula a lista quando o filtro de nota está ativo.
  Future<void> saveDrinkReview(
    String id, {
    required int rating,
    required String comment,
    required String drinkName,
  }) async {
    final currentUser = user;
    if (currentUser == null || rating < 1 || rating > 5) return;
    final now = DateTime.now();
    await store.saveDrinkReview(id, {
      'authorEmail': currentUser.email.toLowerCase(),
      'authorName': currentUser.name,
      'drinkName': drinkName,
      'rating': rating,
      'comment': comment.trim(),
      'updatedAt': now.toIso8601String(),
      'createdAt':
          reviewByCurrentUser(
            id,
            drinkName: drinkName,
          )?['createdAt']?.toString() ??
          now.toIso8601String(),
    });
    drinkReviews = await store.drinkReviews();
    if (selectedExploreFilter == 'best_rated') {
      drinks.sort(_compareExploreDrinks);
    }
    notifyListeners();
  }

  void selectTab(int index) {
    tab = index;
    notifyListeners();
  }

  Future<void> toggleFavorite(FavoriteItem item) async {
    if (user == null) return;
    await store.toggleFavorite(user!.email, item);
    await loadFavorites();
  }

  /// Busca detalhes da API e resolve itens populares que só têm nome conhecido.
  Future<Map<String, dynamic>> drinkDetails(Map<String, dynamic> item) async {
    if (item['_detailsLoaded'] == true) return item;
    final id = item['idDrink']?.toString() ?? '';
    if (item['_needsNameLookup'] == true || id.isEmpty) {
      final name = item['strDrink']?.toString() ?? '';
      final match = await api.findDrinkByName(name);
      if (match == null) throw Exception('Drink não encontrado');
      return api.drinkDetails(match['idDrink'].toString());
    }
    return api.drinkDetails(id);
  }

  Future<Map<String, dynamic>?> resolvePopularDrink(
    Map<String, dynamic> item,
  ) async {
    if (item['_needsNameLookup'] != true) return item;
    final name = item['strDrink']?.toString() ?? '';
    final match = await api.findDrinkByName(name);
    if (match == null) return null;
    final rank = item['_popularRank'];
    return {...match, '_popularRank': rank, '_needsNameLookup': false};
  }
}
