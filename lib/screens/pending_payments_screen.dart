import 'package:flutter/material.dart';
import '../data/database/database_helper.dart';
import '../services/sync_service.dart';

class PendingPaymentsScreen extends StatefulWidget {
  @override
  _PendingPaymentsScreenState createState() => _PendingPaymentsScreenState();
}

class _PendingPaymentsScreenState extends State<PendingPaymentsScreen> {
  final DatabaseHelper _db = DatabaseHelper();
  List<Map<String, dynamic>> _pendingSales = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadPendingSales();
  }

  Future<void> _loadPendingSales() async {
    setState(() => _isLoading = true);
    final sales = await _db.query('sales', where: 'payment_status = ?', whereArgs: ['pending']);
    setState(() {
      _pendingSales = sales;
      _isLoading = false;
    });
  }

  Future<void> _markAsPaid(String saleId) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await _db.update('sales', {
      'id': saleId,
      'payment_status': 'paid',
      'updated_at': now,
    });
    await SyncService.instance.syncNow();
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sale marked as paid')),
      );
    }
    await _loadPendingSales();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Pending Payments')),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _pendingSales.isEmpty
              ? const Center(child: Text('No pending payments'))
              : ListView.builder(
                  itemCount: _pendingSales.length,
                  itemBuilder: (ctx, index) {
                    final sale = _pendingSales[index];
                    return Card(
                      margin: const EdgeInsets.all(8),
                      child: ListTile(
                        title: Text('Sale ID: ${sale['id'].toString().substring(0, 8)}...'),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Amount: KSh ${sale['total_amount']}'),
                            Text('Date: ${DateTime.fromMillisecondsSinceEpoch(sale['sale_date']).toLocal()}'),
                            Text('Cashier: ${sale['cashier_id']}'),
                          ],
                        ),
                        trailing: ElevatedButton(
                          onPressed: () => _markAsPaid(sale['id']),
                          style: ElevatedButton.styleFrom(backgroundColor: Colors.green),
                          child: const Text('Mark as Paid'),
                        ),
                      ),
                    );
                  },
                ),
    );
  }
}
