class CashLog {
  final String id;
  final String? saleId;
  final String? mechanicId;
  final double amount;
  final String type; // 'commission', 'cash_in', 'cash_out'
  final String description;
  final int createdAt;

  CashLog({
    required this.id,
    this.saleId,
    this.mechanicId,
    required this.amount,
    required this.type,
    required this.description,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'sale_id': saleId,
        'mechanic_id': mechanicId,
        'amount': amount,
        'type': type,
        'description': description,
        'created_at': createdAt,
      };

  factory CashLog.fromMap(Map<String, dynamic> map) => CashLog(
        id: map['id'],
        saleId: map['sale_id'],
        mechanicId: map['mechanic_id'],
        amount: map['amount'],
        type: map['type'],
        description: map['description'],
        createdAt: map['created_at'],
      );

  Map<String, dynamic> toJson() => toMap();
}
