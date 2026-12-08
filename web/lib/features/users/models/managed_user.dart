/// Representa un usuario del sistema consultado desde `public.profiles`
/// (y enriquecido con `auth.users.email` cuando `008_user_administration.sql` está instalado).
class ManagedUser {
  const ManagedUser({
    required this.id,
    required this.name,
    required this.role,
    required this.active,
    required this.createdAt,
    this.email = '',
    this.emailConfirmedAt,
    this.lastSignInAt,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final bool active;
  final DateTime createdAt;
  final DateTime? emailConfirmedAt;
  final DateTime? lastSignInAt;

  bool get isAdmin => role == 'admin';

  factory ManagedUser.fromMap(Map<String, dynamic> map) {
    final rawName = (map['name'] as String?)?.trim() ?? '';
    final rawEmail = (map['email'] as String?)?.trim() ?? '';
    return ManagedUser(
      id: map['id'] as String,
      name: rawName.isEmpty ? 'Usuario' : rawName,
      email: rawEmail,
      role: (map['role'] as String?) ?? 'visitor',
      active: (map['active'] as bool?) ?? true,
      createdAt: map['created_at'] is String
          ? DateTime.tryParse(map['created_at'] as String) ?? DateTime.now()
          : DateTime.now(),
      emailConfirmedAt: map['email_confirmed_at'] is String
          ? DateTime.tryParse(map['email_confirmed_at'] as String)
          : null,
      lastSignInAt: map['last_sign_in_at'] is String
          ? DateTime.tryParse(map['last_sign_in_at'] as String)
          : null,
    );
  }

  ManagedUser copyWith({
    String? name,
    String? role,
    bool? active,
  }) {
    return ManagedUser(
      id: id,
      name: name ?? this.name,
      email: email,
      role: role ?? this.role,
      active: active ?? this.active,
      createdAt: createdAt,
      emailConfirmedAt: emailConfirmedAt,
      lastSignInAt: lastSignInAt,
    );
  }
}
