/// Representa el perfil del administrador autenticado (`public.profiles`).
class AdminProfile {
  const AdminProfile({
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

  String get initials {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((s) => s.isNotEmpty)
        .toList();
    if (parts.isEmpty) return 'A';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  factory AdminProfile.fromMap(
    Map<String, dynamic> map, {
    required String email,
  }) {
    final rawCreatedAt = map['created_at'];
    final parsedDate = rawCreatedAt is String
        ? DateTime.tryParse(rawCreatedAt) ?? DateTime.now()
        : DateTime.now();

    final rawName = (map['name'] as String?)?.trim() ?? '';

    return AdminProfile(
      id: map['id'] as String,
      name: rawName.isEmpty ? 'Administrador' : rawName,
      email: email,
      role: (map['role'] as String?) ?? 'visitor',
      active: (map['active'] as bool?) ?? false,
      createdAt: parsedDate,
    );
  }

  AdminProfile copyWith({
    String? name,
    String? email,
    String? role,
    bool? active,
  }) {
    return AdminProfile(
      id: id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      active: active ?? this.active,
      createdAt: createdAt,
    );
  }
}
