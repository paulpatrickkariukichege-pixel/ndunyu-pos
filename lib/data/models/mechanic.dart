class Mechanic {
  final String id;
  final String name;
  final String phone;
  final int createdAt;
  final int updatedAt;

  Mechanic({
    required this.id,
    required this.name,
    required this.phone,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'phone': phone,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory Mechanic.fromMap(Map<String, dynamic> map) => Mechanic(
        id: map['id'],
        name: map['name'],
        phone: map['phone'],
        createdAt: map['created_at'],
        updatedAt: map['updated_at'],
      );

  Map<String, dynamic> toJson() => toMap();
}
