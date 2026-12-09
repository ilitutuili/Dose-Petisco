/// Item salvo pelo usuário; [kind] permite distinguir tipos de conteúdo.
class FavoriteItem {
  const FavoriteItem({
    required this.id,
    required this.name,
    required this.kind,
    this.image = '',
  });

  final String id;
  final String name;
  final String kind;
  final String image;

  /// Serializa os campos persistidos no banco local.
  Map<String, String> toJson() => {
    'id': id,
    'name': name,
    'kind': kind,
    'image': image,
  };

  /// Cria o modelo a partir do registro armazenado.
  factory FavoriteItem.fromJson(Map<String, dynamic> json) => FavoriteItem(
    id: json['id'] as String,
    name: json['name'] as String,
    kind: json['kind'] as String,
    image: (json['image'] as String?) ?? '',
  );
}
