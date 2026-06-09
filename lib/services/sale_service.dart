import 'dart:convert';
import 'package:uuid/uuid.dart';
import '../providers/cart_provider.dart';
import '../data/database/database_helper.dart';

class SaleService {
  final DatabaseHelper _db = DatabaseHelper();

  Future<String> completeSale({
    required String cashierId,
    String? mechanicId,
    required String paymentMethod,
    required List<CartItem> items,
    String? mpesaCode,
    double? cashAmount,
    double? mpesaAmount,
    String paymentStatus = 'paid',
  }) async {
    final db = await _db.database;
    String saleId = '';
    await db.transaction((txn) async {
      final now = DateTime.now().millisecondsSinceEpoch;
      saleId = const Uuid().v4();
      final totalAmount = items.fold(0.0, (sum, i) => sum + (i.actualSoldPrice * i.quantity));
      final commissionPaid = (mechanicId != null) ? _calculateCommission(items) : 0.0;

      // Insert sale directly using txn to ensure atomicity
      await txn.insert('sales', {
        'id': saleId,
        'cashier_id': cashierId,
        'mechanic_id': mechanicId,
        'total_amount': totalAmount,
        'commission_paid': commissionPaid,
        'sale_date': now,
        'synced': 0,
        'payment_method': paymentMethod,
        'mpesa_code': mpesaCode,
        'cash_amount': cashAmount,
        'mpesa_amount': mpesaAmount,
        'payment_status': paymentStatus,
        'created_at': now,
        'updated_at': now,
      });

      // Insert sale items and decrement inventory
      for (var item in items) {
        final saleItemId = Uuid().v4();
        await txn.insert('sale_items', {
          'id': saleItemId,
          'sale_id': saleId,
          'item_id': item.itemId,
          'quantity': item.quantity,
          'buying_price': item.buyingPrice,
          'target_selling_price': item.targetSellingPrice,
          'actual_sold_price': item.actualSoldPrice,
          'created_at': now,
          'updated_at': now,
        });

        // Decrement inventory quantity
        final rows = await txn.rawQuery('SELECT quantity FROM inventory_items WHERE id = ?', [item.itemId]);
        if (rows.isNotEmpty) {
          final current = (rows.first['quantity'] as num).toDouble();
          final newQty = (current - item.quantity).clamp(0, double.infinity);
          await txn.update('inventory_items', {'id': item.itemId, 'quantity': newQty, 'updated_at': now}, where: 'id = ?', whereArgs: [item.itemId]);
        }
      }

      // Add cash log
      final cashLogId = Uuid().v4();
      await txn.insert('cash_logs', {
        'id': cashLogId,
        'sale_id': saleId,
        'mechanic_id': mechanicId,
        'amount': totalAmount,
        'type': 'cash_in',
        'description': 'Sale $saleId',
        'created_at': now,
      });

      if (commissionPaid > 0) {
        final commissionLogId = Uuid().v4();
        await txn.insert('cash_logs', {
          'id': commissionLogId,
          'sale_id': saleId,
          'mechanic_id': mechanicId,
          'amount': -commissionPaid,
          'type': 'commission',
          'description': 'Commission for sale $saleId',
          'created_at': now,
        });

        await txn.insert('sync_queue', {
          'table_name': 'cash_logs',
          'operation': 'INSERT',
          'record_id': commissionLogId,
          'data': jsonEncode({
            'id': commissionLogId,
            'sale_id': saleId,
            'mechanic_id': mechanicId,
            'amount': -commissionPaid,
            'type': 'commission',
            'description': 'Commission for sale $saleId',
            'created_at': now,
          }),
          'created_at': now,
          'synced': 0,
        });
      }

      // Manually add sync_queue entries within the same transaction so they commit atomically
      // Add sale to sync_queue
      await txn.insert('sync_queue', {
        'table_name': 'sales',
        'operation': 'INSERT',
        'record_id': saleId,
        'data': jsonEncode({
          'id': saleId,
          'cashier_id': cashierId,
          'mechanic_id': mechanicId,
          'total_amount': totalAmount,
          'commission_paid': commissionPaid,
          'sale_date': now,
          'synced': 0,
          'payment_method': paymentMethod,
          'mpesa_code': mpesaCode,
          'cash_amount': cashAmount,
          'mpesa_amount': mpesaAmount,
          'payment_status': paymentStatus,
          'created_at': now,
          'updated_at': now,
        }),
        'created_at': now,
        'synced': 0,
      });

      // Add sale_items to sync_queue
      for (var item in items) {
        final saleItemQueueId = Uuid().v4();
        await txn.insert('sync_queue', {
          'table_name': 'sale_items',
          'operation': 'INSERT',
          'record_id': saleItemQueueId,
          'data': jsonEncode({
            'id': saleItemQueueId,
            'sale_id': saleId,
            'item_id': item.itemId,
            'quantity': item.quantity,
            'buying_price': item.buyingPrice,
            'target_selling_price': item.targetSellingPrice,
            'actual_sold_price': item.actualSoldPrice,
            'created_at': now,
            'updated_at': now,
          }),
          'created_at': now,
          'synced': 0,
        });
      }

      // Add cash_log to sync_queue
      await txn.insert('sync_queue', {
        'table_name': 'cash_logs',
        'operation': 'INSERT',
        'record_id': cashLogId,
        'data': jsonEncode({
          'id': cashLogId,
          'sale_id': saleId,
          'mechanic_id': mechanicId,
          'amount': totalAmount,
          'type': 'cash_in',
          'description': 'Sale $saleId',
          'created_at': now,
        }),
        'created_at': now,
        'synced': 0,
      });
    });
    return saleId;
  }

  double _calculateCommission(List<CartItem> items) {
    double totalProfit = 0;
    for (var item in items) {
      final profit = (item.actualSoldPrice - item.buyingPrice) * item.quantity;
      totalProfit += profit;
    }
    return totalProfit * 0.10; // 10% commission
  }
}
