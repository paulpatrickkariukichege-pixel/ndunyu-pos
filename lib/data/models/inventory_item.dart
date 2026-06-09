class InventoryItem {
  final String id;
  final String name;
  final String compatibility;
  final double buyingPrice;
  final double targetSellingPrice;
  final double quantity;
  final int createdAt;
  final int updatedAt;

  InventoryItem({
    required this.id,
    required this.name,
    required this.compatibility,
    required this.buyingPrice,
    required this.targetSellingPrice,
    required this.quantity,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'compatibility': compatibility,
        'buying_price': buyingPrice,
        'target_selling_price': targetSellingPrice,
        'quantity': quantity,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory InventoryItem.fromMap(Map<String, dynamic> map) => InventoryItem(
        id: map['id'],
        name: map['name'],
        compatibility: map['compatibility'],
        buyingPrice: map['buying_price'],
        targetSellingPrice: map['target_selling_price'],
        quantity: map['quantity'],
        createdAt: map['created_at'],
        updatedAt: map['updated_at'],
      );

  Map<String, dynamic> toJson() => toMap();
}
