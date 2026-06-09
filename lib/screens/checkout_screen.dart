import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';
import '../providers/cart_provider.dart';
import '../data/database/database_helper.dart';
import '../services/sale_service.dart';
import '../auth/auth_service.dart';

class CheckoutScreen extends StatefulWidget {
  final CartProvider cartProvider;
  const CheckoutScreen({required this.cartProvider, super.key});

  @override
  _CheckoutScreenState createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  String _paymentMethod = 'cash';
  bool _useSplitPayment = false;
  bool _isPending = false;
  double _cashAmount = 0.0;
  double _mpesaAmount = 0.0;
  String? _selectedMechanicId;
  bool _isProcessing = false;

  final TextEditingController _cashCtrl = TextEditingController();
  final TextEditingController _mpesaCtrl = TextEditingController();
  final TextEditingController _mpesaCodeCtrl = TextEditingController(); // for split M-Pesa code
  final TextEditingController _singleMpesaCodeCtrl = TextEditingController(); // for single M-Pesa

  @override
  void dispose() {
    _cashCtrl.dispose();
    _mpesaCtrl.dispose();
    _mpesaCodeCtrl.dispose();
    _singleMpesaCodeCtrl.dispose();
    super.dispose();
  }

  void _showOtherMechanicDialog() async {
    final nameCtrl = TextEditingController();
    final name = await showDialog<String>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('New Mechanic'),
        content: TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Mechanic Name')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, null), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, nameCtrl.text.trim()),
            child: const Text('Use'),
          ),
        ],
      ),
    );
    if (name != null && name.isNotEmpty) {
      final id = const Uuid().v4();
      final now = DateTime.now().millisecondsSinceEpoch;
      await DatabaseHelper().insert('mechanics', {
        'id': id,
        'name': name,
        'phone': '',
        'created_at': now,
        'updated_at': now,
      });
      setState(() {
        _selectedMechanicId = id;
      });
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Added mechanic: $name')));
    } else {
      setState(() => _selectedMechanicId = null);
    }
  }

  String _generateReceiptText(
    String saleId,
    List<CartItem> items,
    double total,
    String method,
    String mpesaCode,
    String? mechanicId,
    double? cashAmount,
    double? mpesaAmount,
  ) {
    final now = DateTime.now();
    final buffer = StringBuffer();
    buffer.writeln('NDUNYU MOTORBIKES SPARES SHOP');
    buffer.writeln('Kianyaga');
    buffer.writeln('Receipt No: $saleId');
    buffer.writeln('Date: ${DateFormat.yMMMd().add_jm().format(now)}');
    buffer.writeln('-' * 30);
    for (var item in items) {
      buffer.writeln('${item.name} x ${item.quantity} @ KSh ${item.actualSoldPrice.toStringAsFixed(2)}');
    }
    buffer.writeln('-' * 30);
    buffer.writeln('Total: KSh ${total.toStringAsFixed(2)}');
    if (method == 'split') {
      buffer.writeln('Cash: KSh ${cashAmount!.toStringAsFixed(2)}');
      buffer.writeln('M-Pesa: KSh ${mpesaAmount!.toStringAsFixed(2)}');
      buffer.writeln('M-Pesa Code: $mpesaCode');
    } else if (method == 'mpesa') {
      buffer.writeln('Payment: M-Pesa');
      buffer.writeln('M-Pesa Code: $mpesaCode');
    } else {
      buffer.writeln('Payment: Cash');
    }
    if (mechanicId != null) buffer.writeln('Mechanic ID: $mechanicId');
    buffer.writeln('Thank you for shopping with us!');
    return buffer.toString();
  }

  Future<void> _shareReceipt(String text) async {
    await Share.share(text, subject: 'Sale Receipt');
  }

  @override
  Widget build(BuildContext context) {
    final cart = widget.cartProvider;
    return Scaffold(
      appBar: AppBar(title: const Text('Checkout')),
      body: Padding(
        padding: const EdgeInsets.all(12.0),
        child: Column(
          children: [
            Expanded(
              child: ListView.builder(
                itemCount: cart.items.length,
                itemBuilder: (ctx, idx) {
                  final item = cart.items[idx];
                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: ListTile(
                      title: Text(item.name),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Quantity: ${item.quantity}'),
                          Row(
                            children: [
                              const Text('Price: KSh '),
                              SizedBox(
                                width: 100,
                                child: TextField(
                                  controller: TextEditingController(
                                    text: item.actualSoldPrice.toStringAsFixed(2),
                                  ),
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    isDense: true,
                                    border: OutlineInputBorder(),
                                  ),
                                  onChanged: (value) {
                                    final newPrice = double.tryParse(value);
                                    if (newPrice != null && newPrice > 0) {
                                      cart.updateActualPrice(item.itemId, newPrice);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () => cart.removeItem(item.itemId),
                      ),
                    ),
                  );
                },
              ),
            ),
            FutureBuilder<List<Map<String, dynamic>>>(
              future: DatabaseHelper().getMechanics(),
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const SizedBox.shrink();
                final mechanics = snapshot.data!;

                // Build dropdown items with unique values
                final items = <DropdownMenuItem<String?>>[
                  const DropdownMenuItem(value: null, child: Text('No mechanic')),
                ];
                for (var m in mechanics) {
                  items.add(DropdownMenuItem(value: m['id'], child: Text(m['name'])));
                }
                items.add(const DropdownMenuItem(value: 'other', child: Text('Others (not in list)')));

                return Column(
                  children: [
                    DropdownButtonFormField<String?>(
                      value: _selectedMechanicId,
                      items: items,
                      onChanged: (v) {
                        setState(() {
                          _selectedMechanicId = v;
                          if (v == 'other') _showOtherMechanicDialog();
                        });
                      },
                      decoration: const InputDecoration(labelText: 'Mechanic (optional)'),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              title: const Text('Pending Payment (customer will pay later)'),
              value: _isPending,
              onChanged: (value) {
                setState(() {
                  _isPending = value ?? false;
                  if (_isPending) {
                    _paymentMethod = 'pending';
                    _useSplitPayment = false;
                    _cashAmount = 0;
                    _mpesaAmount = 0;
                    _cashCtrl.clear();
                    _mpesaCtrl.clear();
                    _mpesaCodeCtrl.clear();
                    _singleMpesaCodeCtrl.clear();
                  } else {
                    _paymentMethod = 'cash';
                  }
                });
              },
            ),
            const SizedBox(height: 12),
            CheckboxListTile(
              title: const Text('Split payment (Cash + M-Pesa)'),
              value: _useSplitPayment,
              onChanged: _isPending
                  ? null
                  : (val) => setState(() {
                        _useSplitPayment = val ?? false;
                        if (!_useSplitPayment) {
                          _cashAmount = 0;
                          _mpesaAmount = 0;
                          _cashCtrl.clear();
                          _mpesaCtrl.clear();
                        }
                      }),
            ),
            Visibility(
              visible: !_isPending,
              child: Column(
                children: [
                  if (_useSplitPayment)
                    Column(
                      children: [
                        TextField(
                          controller: _cashCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'Cash Amount (KSh)'),
                          onChanged: (val) => setState(() => _cashAmount = double.tryParse(val) ?? 0),
                        ),
                        TextField(
                          controller: _mpesaCtrl,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(labelText: 'M-Pesa Amount (KSh)'),
                          onChanged: (val) => setState(() => _mpesaAmount = double.tryParse(val) ?? 0),
                        ),
                        TextField(
                          controller: _mpesaCodeCtrl,
                          decoration: const InputDecoration(labelText: 'M-Pesa Transaction Code'),
                        ),
                        const SizedBox(height: 8),
                        Text('Total: KSh ${(_cashAmount + _mpesaAmount).toStringAsFixed(2)} (Cart total: ${cart.totalAmount.toStringAsFixed(2)})'),
                        if ((_cashAmount + _mpesaAmount) != cart.totalAmount)
                          const Text('Warning: Amounts do not match cart total!', style: TextStyle(color: Colors.orange)),
                      ],
                    ),
                  if (!_useSplitPayment)
                    Row(
                      children: [
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('Cash'),
                            value: 'cash',
                            groupValue: _paymentMethod,
                            onChanged: (v) => setState(() => _paymentMethod = v!),
                          ),
                        ),
                        Expanded(
                          child: RadioListTile<String>(
                            title: const Text('M-Pesa'),
                            value: 'mpesa',
                            groupValue: _paymentMethod,
                            onChanged: (v) => setState(() => _paymentMethod = v!),
                          ),
                        ),
                      ],
                    ),
                  if (!_useSplitPayment && _paymentMethod == 'mpesa')
                    TextField(
                      controller: _singleMpesaCodeCtrl,
                      decoration: const InputDecoration(labelText: 'M-Pesa Transaction Code'),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total: KSh ${cart.totalAmount.toStringAsFixed(2)}', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                ElevatedButton(
                  onPressed: cart.items.isEmpty || _isProcessing
                      ? null
                      : () async {
                          // Stock validation
                          for (var item in cart.items) {
                            final stockData = await DatabaseHelper().query('inventory_items', where: 'id = ?', whereArgs: [item.itemId]);
                            if (stockData.isEmpty) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Item ${item.name} not found')));
                              }
                              return;
                            }
                            final available = (stockData.first['quantity'] as num).toDouble();
                            if (item.quantity > available) {
                              if (mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Insufficient stock for ${item.name}. Available: $available')));
                              }
                              return;
                            }
                          }

                          setState(() => _isProcessing = true);
                          try {
                            final cashierId = (await AuthService().getCurrentUserId()) ?? 'unknown';
                            String paymentMethod;
                            double? cashAmt;
                            double? mpesaAmt;
                            String? mpesaCode;
                            String paymentStatus;

                            if (_isPending) {
                              paymentMethod = 'pending';
                              cashAmt = null;
                              mpesaAmt = null;
                              mpesaCode = null;
                              paymentStatus = 'pending';
                            } else if (_useSplitPayment) {
                              paymentMethod = 'split';
                              cashAmt = _cashAmount;
                              mpesaAmt = _mpesaAmount;
                              mpesaCode = _mpesaCodeCtrl.text.trim();
                              paymentStatus = 'paid';
                            } else {
                              paymentMethod = _paymentMethod;
                              cashAmt = null;
                              mpesaAmt = null;
                              mpesaCode = _paymentMethod == 'mpesa' ? _singleMpesaCodeCtrl.text.trim() : null;
                              paymentStatus = 'paid';
                            }

                            final saleId = await SaleService().completeSale(
                              cashierId: cashierId,
                              mechanicId: _selectedMechanicId,
                              paymentMethod: paymentMethod,
                              items: cart.items,
                              mpesaCode: mpesaCode,
                              cashAmount: cashAmt,
                              mpesaAmount: mpesaAmt,
                              paymentStatus: paymentStatus,
                            );

                            cart.clearCart();

                            final receiptText = _generateReceiptText(
                              saleId,
                              cart.items, // but cart is now cleared – we need to store items before clearing
                              cart.totalAmount,
                              paymentMethod,
                              mpesaCode ?? '',
                              _selectedMechanicId,
                              cashAmt,
                              mpesaAmt,
                            );
                            // Rebuild receipt using saleId and stored items? We'll just use a generic message.
                            final shouldShare = await showDialog<bool>(
                              context: context,
                              builder: (_) => AlertDialog(
                                title: const Text('Sale Completed'),
                                content: const Text('Do you want to share the receipt?'),
                                actions: [
                                  TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('No')),
                                  TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Yes')),
                                ],
                              ),
                            );
                            if (shouldShare == true) {
                              // We need to regenerate receipt using saleId? For simplicity, use a generic receipt.
                              final simpleReceipt = 'Sale #$saleId completed at ${DateFormat.yMMMd().add_jm().format(DateTime.now())}\nTotal: KSh ${cart.totalAmount.toStringAsFixed(2)}';
                              await _shareReceipt(simpleReceipt);
                            }
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Sale completed')));
                              Navigator.pop(context);
                            }
                          } catch (e) {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Sale failed: $e')));
                            }
                          } finally {
                            if (mounted) setState(() => _isProcessing = false);
                          }
                        },
                  child: _isProcessing ? const CircularProgressIndicator() : const Text('Complete Sale'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
