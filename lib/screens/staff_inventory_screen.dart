import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../data/database/database_helper.dart';
import '../providers/cart_provider.dart';
import 'checkout_screen.dart';

class StaffInventoryScreen extends StatefulWidget {
  @override
  _StaffInventoryScreenState createState() => _StaffInventoryScreenState();
}

class _StaffInventoryScreenState extends State<StaffInventoryScreen> {
  final DatabaseHelper _db = DatabaseHelper();
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _filteredItems = [];
  String _searchQuery = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadInventory();
  }

  Future<void> _loadInventory() async {
    setState(() => _isLoading = true);
    final items = await _db.getInventoryForStaff();
    setState(() {
      _items = items;
      _filteredItems = items;
      _isLoading = false;
    });
  }

  void _filterItems(String query) {
    setState(() {
      _searchQuery = query;
      _filteredItems = _items.where((item) {
        final name = item['name'].toString().toLowerCase();
        final compatibility = (item['compatibility'] ?? '').toString().toLowerCase();
        final search = query.toLowerCase();
        return name.contains(search) || compatibility.contains(search);
      }).toList();
    });
  }

  void _addToCart(Map<String, dynamic> item, int delta) {
    final cart = Provider.of<CartProvider>(context, listen: false);
    final existingIndex = cart.items.indexWhere((i) => i.itemId == item['id']);

    if (delta > 0) {
      if (existingIndex != -1) {
        final currentQty = cart.items[existingIndex].quantity;
        cart.updateQuantity(item['id'], currentQty + delta);
      } else {
        cart.addItem(CartItem(
          itemId: item['id'],
          name: item['name'],
          targetSellingPrice: (item['target_selling_price'] as num).toDouble(),
          actualSoldPrice: (item['target_selling_price'] as num).toDouble(),
          quantity: delta.toDouble(),
          buyingPrice: (item['buying_price'] as num).toDouble(),
        ));
      }
    } else if (delta < 0) {
      if (existingIndex != -1) {
        final currentQty = cart.items[existingIndex].quantity;
        if (currentQty + delta <= 0) {
          cart.removeItem(item['id']);
        } else {
          cart.updateQuantity(item['id'], currentQty + delta);
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = Provider.of<CartProvider>(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventory'),
        actions: [
          IconButton(
            icon: Stack(
              children: [
                const Icon(Icons.shopping_cart),
                if (cart.items.isNotEmpty)
                  Positioned(
                    right: 0,
                    top: 0,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: const BoxDecoration(
                        color: Colors.red,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(minWidth: 12, minHeight: 12),
                      child: Text(
                        cart.items.length.toString(),
                        style: const TextStyle(color: Colors.white, fontSize: 10),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
              ],
            ),
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => CheckoutScreen(cartProvider: cart),
                ),
              );
              // Refresh inventory after returning from checkout (a sale might have been made)
              _loadInventory();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'Search by name or compatibility',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
              ),
              onChanged: _filterItems,
            ),
          ),
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    itemCount: _filteredItems.length,
                    itemBuilder: (ctx, index) {
                      final item = _filteredItems[index];
                      final cartItem = cart.items.firstWhere(
                        (ci) => ci.itemId == item['id'],
                        orElse: () => CartItem(
                          itemId: '',
                          name: '',
                          targetSellingPrice: 0,
                          actualSoldPrice: 0,
                          quantity: 0,
                          buyingPrice: 0,
                        ),
                      );
                      final qtyInCart = cartItem.quantity.toInt();

                      return Card(
                        margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        child: ListTile(
                          title: Text(item['name']),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Compatibility: ${item['compatibility'] ?? 'N/A'}'),
                              Text('Target Price: KSh ${(item['target_selling_price'] as num).toDouble().toStringAsFixed(2)}'),
                              Text('Stock: ${item['quantity']}'),
                            ],
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.remove),
                                onPressed: qtyInCart > 0 ? () => _addToCart(item, -1) : null,
                              ),
                              Container(
                                width: 40,
                                alignment: Alignment.center,
                                child: Text(qtyInCart.toString()),
                              ),
                              IconButton(
                                icon: const Icon(Icons.add),
                                onPressed: () => _addToCart(item, 1),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
