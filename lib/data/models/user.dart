class User {
  final String id;
  final String username;
  final String role; // 'admin' or 'staff'
  final String passwordHash;
  final int createdAt;
  final int updatedAt;

  User({
    required this.id,
    required this.username,
    required this.role,
    required this.passwordHash,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'username': username,
        'role': role,
        'password_hash': passwordHash,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory User.fromMap(Map<String, dynamic> map) => User(
        id: map['id'],
        username: map['username'],
        role: map['role'],
        passwordHash: map['password_hash'],
        createdAt: map['created_at'],
        updatedAt: map['updated_at'],
      );

  Map<String, dynamic> toJson() => toMap();
}
