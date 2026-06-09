class Sale {
  final String id;
  final String cashierId;
  final String? mechanicId;
  final double totalAmount;
  final double commissionPaid;
  final int saleDate;
  final int synced;
  final String? paymentMethod; // 'cash' or 'mpesa'
  final int createdAt;
  final int updatedAt;

  Sale({
    required this.id,
    required this.cashierId,
    this.mechanicId,
    required this.totalAmount,
    required this.commissionPaid,
    required this.saleDate,
    required this.synced,
    this.paymentMethod,
    required this.createdAt,
    required this.updatedAt,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'cashier_id': cashierId,
    'mechanic_id': mechanicId,
    'total_amount': totalAmount,
    'commission_paid': commissionPaid,
    'sale_date': saleDate,
    'synced': synced,
    'payment_method': paymentMethod,
    'created_at': createdAt,
    'updated_at': updatedAt,
  };

  factory Sale.fromMap(Map<String, dynamic> map) => Sale(
    id: map['id'],
    cashierId: map['cashier_id'],
    mechanicId: map['mechanic_id'],
    totalAmount: map['total_amount'],
    commissionPaid: map['commission_paid'],
    saleDate: map['sale_date'],
    synced: map['synced'],
    paymentMethod: map['payment_method'],
    createdAt: map['created_at'],
    updatedAt: map['updated_at'],
  );

  Map<String, dynamic> toJson() => toMap();
}
