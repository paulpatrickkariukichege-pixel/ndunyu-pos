import 'dart:io';
import 'package:flutter/material.dart';
import 'package:excel/excel.dart';
import 'package:file_picker/file_picker.dart';
import 'package:uuid/uuid.dart';
import '../data/database/database_helper.dart';

class AdminInventoryScreen extends StatefulWidget {
  @override
  _AdminInventoryScreenState createState() => _AdminInventoryScreenState();
}

class _AdminInventoryScreenState extends State<AdminInventoryScreen> {
  final DatabaseHelper _db = DatabaseHelper();
  List<Map<String, dynamic>> _items = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInventory();
  }

  Future<void> _loadInventory() async {
    setState(() => _isLoading = true);
    final items = await _db.getInventory();
    setState(() {
      _items = items;
      _isLoading = false;
    });
  }

  Future<void> _addOrEditItem([Map<String, dynamic>? existingItem]) async {
    final isEditing = existingItem != null;
    final nameCtrl = TextEditingController(text: existingItem?['name'] ?? '');
    final compatCtrl = TextEditingController(text: existingItem?['compatibility'] ?? '');
    final buyingCtrl = TextEditingController(text: existingItem?['buying_price']?.toString() ?? '');
    final targetCtrl = TextEditingController(text: existingItem?['target_selling_price']?.toString() ?? '');
    final qtyCtrl = TextEditingController(text: existingItem?['quantity']?.toString() ?? '');

    final result = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(isEditing ? 'Edit Item' : 'Add Item'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: nameCtrl, decoration: InputDecoration(labelText: 'Name*')),
              TextField(controller: compatCtrl, decoration: InputDecoration(labelText: 'Compatibility (optional)')),
              TextField(controller: buyingCtrl, decoration: InputDecoration(labelText: 'Buying Price*'), keyboardType: TextInputType.number),
              TextField(controller: targetCtrl, decoration: InputDecoration(labelText: 'Target Selling Price*'), keyboardType: TextInputType.number),
              TextField(controller: qtyCtrl, decoration: InputDecoration(labelText: 'Quantity*'), keyboardType: TextInputType.number),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Cancel')),
          ElevatedButton(
            onPressed: () async {
              final name = nameCtrl.text.trim();
              if (name.isEmpty) return;
              final buying = double.tryParse(buyingCtrl.text.trim()) ?? 0;
              final target = double.tryParse(targetCtrl.text.trim()) ?? 0;
              final qty = double.tryParse(qtyCtrl.text.trim()) ?? 0;
              final now = DateTime.now().millisecondsSinceEpoch;
              if (isEditing) {
                await _db.update('inventory_items', {
                  'id': existingItem!['id'],
                  'name': name,
                  'compatibility': compatCtrl.text.trim(),
                  'buying_price': buying,
                  'target_selling_price': target,
                  'quantity': qty,
                  'updated_at': now,
                });
              } else {
                await _db.insert('inventory_items', {
                  'id': Uuid().v4(),
                  'name': name,
                  'compatibility': compatCtrl.text.trim(),
                  'buying_price': buying,
                  'target_selling_price': target,
                  'quantity': qty,
                  'created_at': now,
                  'updated_at': now,
                });
              }
              Navigator.pop(context, true);
            },
            child: Text('Save'),
          ),
        ],
      ),
    );
    if (result == true) await _loadInventory();
  }

  Future<void> _deleteItem(String id) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Delete Item'),
        content: Text('Are you sure? This will affect past sales records.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (confirm == true) {
      await _db.delete('inventory_items', id);
      await _loadInventory();
    }
  }

  Future<void> _importFromExcel() async {
    final markupCtrl = TextEditingController(text: '30');
    final markup = await showDialog<double>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Excel Import'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Set markup percentage for target selling price:'),
            TextField(
              controller: markupCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Markup %'),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, null), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () {
              final val = double.tryParse(markupCtrl.text.trim()) ?? 30;
              Navigator.pop(context, val);
            },
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (markup == null) return;

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['xlsx'],
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No file selected')),
      );
      return;
    }

    final pickedFile = result.files.first;
    List<int>? bytes = pickedFile.bytes;
    if (bytes == null) {
      final path = pickedFile.path;
      if (path == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not read selected file')),
        );
        return;
      }
      bytes = await File(path).readAsBytes();
    }

    if (bytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('File is empty')),
      );
      return;
    }

    await _processExcelBytes(bytes, markup);
  }

  Future<void> _processExcelBytes(List<int> bytes, double markup) async {
    Excel? excel;
    try {
      excel = Excel.decodeBytes(bytes);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Invalid Excel file: $e')),
      );
      return;
    }
    final sheet = excel.tables[excel.tables.keys.first];
    if (sheet == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No sheet found')),
      );
      return;
    }

    int inserted = 0, updated = 0, skippedNoName = 0, skippedNoQty = 0, skippedNoPrice = 0;
    for (int i = 1; i < sheet.rows.length; i++) {
      final row = sheet.rows[i];
      if (row.length < 4) {
        skippedNoName++;
        continue;
      }
      final name = row[1]?.value?.toString().trim();
      if (name == null || name.isEmpty) {
        skippedNoName++;
        continue;
      }
      final qtyStr = row[2]?.value?.toString().trim();
      final qty = double.tryParse(qtyStr ?? '0');
      if (qty == null || qty <= 0) {
        skippedNoQty++;
        continue;
      }
      final priceStr = row[3]?.value?.toString().trim();
      final price = double.tryParse(priceStr ?? '0');
      if (price == null || price <= 0) {
        skippedNoPrice++;
        continue;
      }
      final targetPrice = price * (1 + markup / 100);
      final now = DateTime.now().millisecondsSinceEpoch;
      final existing = await _db.query('inventory_items',
          where: 'LOWER(name) = ?', whereArgs: [name.toLowerCase()]);
      if (existing.isNotEmpty) {
        await _db.update('inventory_items', {
          'id': existing.first['id'],
          'name': name,
          'compatibility': '',
          'buying_price': price,
          'target_selling_price': targetPrice,
          'quantity': qty,
          'updated_at': now,
        });
        updated++;
      } else {
        await _db.insert('inventory_items', {
          'id': const Uuid().v4(),
          'name': name,
          'compatibility': '',
          'buying_price': price,
          'target_selling_price': targetPrice,
          'quantity': qty,
          'created_at': now,
          'updated_at': now,
        });
        inserted++;
      }
    }
    final msg = 'Imported: $inserted, Updated: $updated, Skipped: (no name: $skippedNoName, no qty: $skippedNoQty, no price: $skippedNoPrice)';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    await _loadInventory();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Inventory Management'),
        actions: [
          IconButton(
            icon: Icon(Icons.file_upload),
            onPressed: _importFromExcel,
            tooltip: 'Import Excel',
          ),
        ],
      ),
      body: _isLoading
          ? Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: _items.length,
              itemBuilder: (ctx, index) {
                final item = _items[index];
                return Card(
                  margin: EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  child: ListTile(
                    title: Text(item['name']),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Compatibility: ${item['compatibility'] ?? 'N/A'}'),
                        Text('Buying: KSh ${(item['buying_price'] as num).toDouble().toStringAsFixed(2)}'),
                        Text('Target: KSh ${(item['target_selling_price'] as num).toDouble().toStringAsFixed(2)}'),
                        Text('Stock: ${item['quantity']}'),
                      ],
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: Icon(Icons.edit),
                          onPressed: () => _addOrEditItem(item),
                        ),
                        IconButton(
                          icon: Icon(Icons.delete, color: Colors.red),
                          onPressed: () => _deleteItem(item['id']),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addOrEditItem(),
        child: Icon(Icons.add),
        tooltip: 'Add item',
      ),
    );
  }
}
