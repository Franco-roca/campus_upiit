/// Representa el perfil complementario del usuario almacenado en `public.profiles`.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.active,
    required this.createdAt,
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final bool active;
  final DateTime createdAt;

  bool get isAdmin => role == 'admin';
  bool get isVisitor => role == 'visitor';

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((segment) => segment.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'U';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  factory UserProfile.fromMap(
    Map<String, dynamic> map, {
    required String email,
  }) {
    final rawCreatedAt = map['created_at'];
    final parsedDate = rawCreatedAt is String
        ? DateTime.tryParse(rawCreatedAt) ?? DateTime.now()
        : DateTime.now();

    final rawName = (map['name'] as String?)?.trim() ?? '';

    return UserProfile(
      id: map['id'] as String,
      name: rawName.isEmpty ? 'Usuario' : rawName,
      email: email,
      role: (map['role'] as String?) ?? 'visitor',
      active: (map['active'] as bool?) ?? true,
      createdAt: parsedDate,
    );
  }

  UserProfile copyWith({
    String? name,
    String? email,
    String? role,
    bool? active,
  }) {
    return UserProfile(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      active: active ?? this.active,
      createdAt: createdAt,
    );
  }
}
