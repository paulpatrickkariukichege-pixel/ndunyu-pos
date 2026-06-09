import 'package:flutter/material.dart';

class CartItem {
  final String itemId;
  final String name;
  final double targetSellingPrice;
  double actualSoldPrice;
  double quantity;
  final double buyingPrice; // used for commission calculation, never shown to staff

  CartItem({
    required this.itemId,
    required this.name,
    required this.targetSellingPrice,
    required this.actualSoldPrice,
    required this.quantity,
    required this.buyingPrice,
  });
}

class CartProvider extends ChangeNotifier {
  List<CartItem> _items = [];

  List<CartItem> get items => _items;

  double get totalAmount {
    return _items.fold(0, (sum, item) => sum + (item.actualSoldPrice * item.quantity));
  }

  void addItem(CartItem item) {
    final existingIndex = _items.indexWhere((i) => i.itemId == item.itemId);
    if (existingIndex != -1) {
      _items[existingIndex].quantity += item.quantity;
    } else {
      _items.add(item);
    }
    notifyListeners();
  }

  void removeItem(String itemId) {
    _items.removeWhere((i) => i.itemId == itemId);
    notifyListeners();
  }

  void updateQuantity(String itemId, double newQuantity) {
    final index = _items.indexWhere((i) => i.itemId == itemId);
    if (index != -1) {
      if (newQuantity <= 0) {
        _items.removeAt(index);
      } else {
        _items[index].quantity = newQuantity;
      }
      notifyListeners();
    }
  }

  void updateActualPrice(String itemId, double newPrice) {
    final index = _items.indexWhere((i) => i.itemId == itemId);
    if (index != -1) {
      _items[index].actualSoldPrice = newPrice;
      notifyListeners();
    }
  }

  void clearCart() {
    _items.clear();
    notifyListeners();
  }
}
