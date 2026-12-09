import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sembast/sembast_io.dart';
import 'package:sembast/sembast_memory.dart';
import 'package:sembast_web/sembast_web.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../modelos/usuario_app.dart';
import '../modelos/item_favorito.dart';

/// Persistência local Sembast; migra uma vez os dados legados do SharedPreferences.
/// A fábrica e o caminho podem ser injetados para permitir testes em memória.
class LocalStore {
  LocalStore({this._factory, this._databasePath});

  static const _usersKey = 'dose_users';
  static const _favoritesKey = 'dose_favorites';
  static const _reviewsKey = 'dose_drink_reviews';
  static const _sessionKey = 'session_email';
  static const _settingsKey = 'dose_settings';
  static const _migrationKey = '_shared_preferences_migrated_v1';
  static const _iterations = 210000;
  static final _dbStore = StoreRef<String, Object?>.main();

  final DatabaseFactory? _factory;
  final String? _databasePath;
  Future<Database>? _databaseFuture;

  Future<Database> get _database => _databaseFuture ??= _openDatabase();

  /// Abre o banco persistente nativo ou o armazenamento IndexedDB na web.
  Future<Database> _openDatabase() async {
    final factory =
        _factory ?? (kIsWeb ? databaseFactoryWeb : databaseFactoryIo);
    final path =
        _databasePath ??
        (kIsWeb
            ? 'dose_petisco.db'
            : p.join(
                (await getApplicationSupportDirectory()).path,
                'dose_petisco.db',
              ));
    final database = await factory.openDatabase(path);
    await _migrateSharedPreferences(database);
    return database;
  }

  /// Copia registros antigos em uma transação antes de remover as chaves legadas.
  /// Chaves alheias ao app são preservadas e a marca evita repetir a migração.
  Future<void> _migrateSharedPreferences(Database database) async {
    final prefs = await SharedPreferences.getInstance();
    final migrated = await _dbStore.record(_migrationKey).get(database);
    if (migrated == true) return;

    final entries = <String, Object?>{};
    for (final key in [_usersKey, _favoritesKey, _reviewsKey, _settingsKey]) {
      final raw = prefs.getString(key);
      if (raw != null && await _dbStore.record(key).get(database) == null) {
        entries[key] = jsonDecode(raw);
      }
    }
    final session = prefs.getString(_sessionKey);
    if (session != null &&
        await _dbStore.record(_sessionKey).get(database) == null) {
      entries[_sessionKey] = session;
    }
    for (final key in prefs.getKeys().where(
      (key) => key.startsWith('drink_day_'),
    )) {
      final raw = prefs.getString(key);
      if (raw != null && await _dbStore.record(key).get(database) == null) {
        entries[key] = jsonDecode(raw);
      }
    }
    await database.transaction((transaction) async {
      for (final entry in entries.entries) {
        await _dbStore.record(entry.key).put(transaction, entry.value);
      }
      await _dbStore.record(_migrationKey).put(transaction, true);
    });
    for (final key in [
      _usersKey,
      _favoritesKey,
      _reviewsKey,
      _sessionKey,
      _settingsKey,
      ...prefs.getKeys().where((key) => key.startsWith('drink_day_')),
    ]) {
      await prefs.remove(key);
    }
  }

  String _drinkDayKey(String email) => 'drink_day_${email.toLowerCase()}';

  /// Retorna o histórico anual da conta, descartando o ciclo de outro ano.
  Future<Map<String, dynamic>> drinkDayHistory(String email, int year) async {
    final raw = await _dbStore.record(_drinkDayKey(email)).get(await _database);
    if (raw is! Map) return {'year': year, 'usedIds': <String>[]};
    final decoded = Map<String, dynamic>.from(raw);
    if ((decoded['year'] as num?)?.toInt() != year) {
      return {'year': year, 'usedIds': <String>[]};
    }
    return decoded;
  }

  /// Persiste o sorteio atual e os IDs já usados neste ano.
  Future<void> saveDrinkDayHistory(
    String email,
    Map<String, dynamic> history,
  ) async => _dbStore.record(_drinkDayKey(email)).put(await _database, history);

  /// Lê preferências globais do aplicativo.
  Future<Map<String, dynamic>> settings() => _readMap(_settingsKey);

  /// Grava preferências globais sem manter configurações no SharedPreferences.
  Future<void> saveSettings(Map<String, dynamic> settings) =>
      _writeMap(_settingsKey, settings);

  /// Atualiza apenas o nome e preserva e-mail e hash existente.
  Future<String?> updateUserName(String email, String name) async {
    final users = await _readMap(_usersKey);
    final raw = users[email];
    if (raw is! Map) return 'Conta não encontrada.';
    final user = AppUser.fromJson(Map<String, dynamic>.from(raw));
    users[email] = AppUser(
      name: name.trim(),
      email: user.email,
      passwordHash: user.passwordHash,
    ).toJson();
    await _writeMap(_usersKey, users);
    return null;
  }

  /// Valida a senha atual e substitui o hash pela derivação da nova senha.
  Future<String?> updatePassword(
    String email,
    String currentPassword,
    String newPassword,
  ) async {
    final users = await _readMap(_usersKey);
    final raw = users[email];
    if (raw is! Map) return 'Conta não encontrada.';
    final user = AppUser.fromJson(Map<String, dynamic>.from(raw));
    if (!_verifyPassword(currentPassword, user.passwordHash)) {
      return 'A senha atual está incorreta.';
    }
    users[email] = AppUser(
      name: user.name,
      email: user.email,
      passwordHash: _hashPassword(newPassword),
    ).toJson();
    await _writeMap(_usersKey, users);
    return null;
  }

  /// Lê um registro de mapa, aceitando também JSON legado para compatibilidade.
  Future<Map<String, dynamic>> _readMap(String key) async {
    final raw = await _dbStore.record(key).get(await _database);
    if (raw is Map) return Map<String, dynamic>.from(raw);
    if (raw is String) return Map<String, dynamic>.from(jsonDecode(raw) as Map);
    return {};
  }

  /// Substitui atomicamente o valor da chave no banco local.
  Future<void> _writeMap(String key, Map<String, dynamic> value) async =>
      _dbStore.record(key).put(await _database, value);

  /// Deriva senha com PBKDF2-HMAC-SHA256 e um salt aleatório individual.
  String _hashPassword(String password) {
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256));
    final digest = _deriveKey(password, salt, _iterations);
    return 'pbkdf2-sha256:$_iterations:${base64Encode(salt)}:${base64Encode(digest)}';
  }

  /// Verifica PBKDF2 ou, só para migração, o hash SHA-256 anterior.
  bool _verifyPassword(String password, String stored) {
    final parts = stored.split(':');
    if (parts.length == 4 && parts[0] == 'pbkdf2-sha256') {
      final rounds = int.tryParse(parts[1]);
      if (rounds == null || rounds < 1 || rounds > 1000000) return false;
      try {
        final actual = _deriveKey(password, base64Decode(parts[2]), rounds);
        return _constantTimeEquals(actual, base64Decode(parts[3]));
      } on FormatException {
        return false;
      }
    }
    final legacy = sha256.convert(utf8.encode(password)).toString();
    return _constantTimeEquals(utf8.encode(legacy), utf8.encode(stored));
  }

  /// Deriva um bloco de 256 bits conforme PBKDF2 para HMAC-SHA256.
  List<int> _deriveKey(String password, List<int> salt, int rounds) {
    const blockIndex = [0, 0, 0, 1];
    final hmac = Hmac(sha256, utf8.encode(password));
    var block = hmac.convert([...salt, ...blockIndex]).bytes;
    final result = List<int>.from(block);
    for (var round = 1; round < rounds; round++) {
      block = hmac.convert(block).bytes;
      for (var index = 0; index < result.length; index++) {
        result[index] ^= block[index];
      }
    }
    return result;
  }

  /// Compara todos os bytes para evitar saída antecipada pela posição da diferença.
  bool _constantTimeEquals(List<int> left, List<int> right) {
    var difference = left.length ^ right.length;
    final length = max(left.length, right.length);
    for (var index = 0; index < length; index++) {
      difference |=
          (index < left.length ? left[index] : 0) ^
          (index < right.length ? right[index] : 0);
    }
    return difference == 0;
  }

  /// Cria uma conta local; o texto da senha não é persistido.
  Future<String?> register(String name, String email, String password) async {
    final users = await _readMap(_usersKey);
    if (users.containsKey(email)) return 'Este e-mail já está cadastrado.';
    users[email] = AppUser(
      name: name,
      email: email,
      passwordHash: _hashPassword(password),
    ).toJson();
    await _writeMap(_usersKey, users);
    return null;
  }

  /// Aceita SHA-256 legado e atualiza o registro após login válido.
  Future<AppUser?> login(String email, String password) async {
    final users = await _readMap(_usersKey);
    final raw = users[email];
    if (raw is! Map) return null;
    final user = AppUser.fromJson(Map<String, dynamic>.from(raw));
    if (!_verifyPassword(password, user.passwordHash)) return null;
    if (!user.passwordHash.startsWith('pbkdf2-sha256:')) {
      final upgraded = AppUser(
        name: user.name,
        email: user.email,
        passwordHash: _hashPassword(password),
      );
      users[email] = upgraded.toJson();
      await _writeMap(_usersKey, users);
      return upgraded;
    }
    return user;
  }

  /// Recupera o perfil pelo e-mail usado como chave da conta.
  Future<AppUser?> userForEmail(String email) async {
    final raw = (await _readMap(_usersKey))[email];
    return raw is Map ? AppUser.fromJson(Map<String, dynamic>.from(raw)) : null;
  }

  /// Retorna apenas os favoritos associados à conta solicitada.
  Future<List<FavoriteItem>> favorites(String email) async {
    final raw = (await _readMap(_favoritesKey))[email];
    if (raw is! List) return [];
    return raw
        .map(
          (item) =>
              FavoriteItem.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  /// Adiciona ou remove um favorito mantendo isoladas as listas por usuário.
  Future<void> toggleFavorite(String email, FavoriteItem item) async {
    final all = await _readMap(_favoritesKey);
    final current = await favorites(email);
    final exists = current.any(
      (saved) => saved.id == item.id && saved.kind == item.kind,
    );
    final updated = exists
        ? current
              .where((saved) => saved.id != item.id || saved.kind != item.kind)
              .toList()
        : [...current, item];
    all[email] = updated.map((saved) => saved.toJson()).toList();
    await _writeMap(_favoritesKey, all);
  }

  /// Lê avaliações válidas e ignora registros malformados individualmente.
  Future<Map<String, List<Map<String, dynamic>>>> drinkReviews() async {
    final stored = await _readMap(_reviewsKey);
    return {
      for (final entry in stored.entries)
        if (entry.value is List)
          entry.key: (entry.value as List)
              .whereType<Map>()
              .map((review) => Map<String, dynamic>.from(review))
              .toList(),
    };
  }

  /// Mantém no máximo uma avaliação por pessoa e drink, preservando a data original.
  Future<void> saveDrinkReview(
    String drinkId,
    Map<String, dynamic> review,
  ) async {
    final reviews = await _readMap(_reviewsKey);
    final current = (reviews[drinkId] as List? ?? [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    final author = review['authorEmail']?.toString().toLowerCase();
    final index = current.indexWhere(
      (item) => item['authorEmail']?.toString().toLowerCase() == author,
    );
    final savedReview = Map<String, dynamic>.from(review);
    if (index == -1) {
      current.add(savedReview);
    } else {
      savedReview['createdAt'] = current[index]['createdAt'];
      current[index] = savedReview;
    }
    reviews[drinkId] = current;
    await _writeMap(_reviewsKey, reviews);
  }

  /// Salva a conta autenticada para reabrir a sessão na próxima execução.
  Future<void> saveSession(String email) async =>
      _dbStore.record(_sessionKey).put(await _database, email);

  /// Retorna o e-mail da sessão anterior, se existir.
  Future<String?> sessionEmail() async =>
      await _dbStore.record(_sessionKey).get(await _database) as String?;

  /// Encerra a sessão sem remover conta, avaliações ou favoritos.
  Future<void> clearSession() async =>
      _dbStore.record(_sessionKey).delete(await _database);

  @visibleForTesting
  static DatabaseFactory get memoryDatabaseFactory => databaseFactoryMemory;
}
