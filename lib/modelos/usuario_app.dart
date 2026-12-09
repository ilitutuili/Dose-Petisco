/// Conta local. O campo [passwordHash] guarda apenas o derivado da senha.
class AppUser {
  const AppUser({
    required this.name,
    required this.email,
    required this.passwordHash,
  });

  final String name;
  final String email;
  final String passwordHash;

  /// Converte a conta para o mapa usado pelo banco local.
  Map<String, Object> toJson() => {
    'name': name,
    'email': email,
    'passwordHash': passwordHash,
  };

  /// Reconstrói a conta a partir de um registro salvo.
  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    name: json['name'] as String,
    email: json['email'] as String,
    passwordHash: json['passwordHash'] as String,
  );
}
