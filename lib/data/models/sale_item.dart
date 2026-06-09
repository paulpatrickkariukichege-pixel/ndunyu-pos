class SaleItem {
  final String id;
  final String saleId;
  final String itemId;
  final double quantity;
  final double buyingPrice;
  final double targetSellingPrice;
  final double actualSoldPrice;
  final int createdAt;
  final int updatedAt;

  SaleItem({
    required this.id,
    required this.saleId,
    required this.itemId,
    required this.quantity,
    required this.buyingPrice,
    required this.targetSellingPrice,
    required this.actualSoldPrice,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'sale_id': saleId,
        'item_id': itemId,
        'quantity': quantity,
        'buying_price': buyingPrice,
        'target_selling_price': targetSellingPrice,
        'actual_sold_price': actualSoldPrice,
        'created_at': createdAt,
        'updated_at': updatedAt,
      };

  factory SaleItem.fromMap(Map<String, dynamic> map) => SaleItem(
        id: map['id'],
        saleId: map['sale_id'],
        itemId: map['item_id'],
        quantity: map['quantity'],
        buyingPrice: map['buying_price'],
        targetSellingPrice: map['target_selling_price'],
        actualSoldPrice: map['actual_sold_price'],
        createdAt: map['created_at'],
        updatedAt: map['updated_at'],
      );

  Map<String, dynamic> toJson() => toMap();
}
