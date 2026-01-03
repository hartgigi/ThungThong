import 'package:flutter/foundation.dart';
import '../models/menu_model.dart';
import '../models/order_model.dart';

class CartItem {
  final MenuModel menu;
  int quantity;
  String? notes;

  CartItem({
    required this.menu,
    this.quantity = 1,
    this.notes,
  });

  double get subtotal => menu.price * quantity;
}

class CartProvider with ChangeNotifier {
  final List<CartItem> _items = [];

  List<CartItem> get items => _items;

  double get totalPrice {
    return _items.fold(0.0, (sum, item) => sum + item.subtotal);
  }

  int get totalItems {
    return _items.fold(0, (sum, item) => sum + item.quantity);
  }

  bool get isEmpty => _items.isEmpty;

  void addItem(MenuModel menu, {int quantity = 1, String? notes}) {
    final existingIndex = _items.indexWhere((item) => item.menu.id == menu.id);

    if (existingIndex >= 0) {
      _items[existingIndex].quantity += quantity;
      if (notes != null) {
        _items[existingIndex].notes = notes;
      }
    } else {
      _items.add(CartItem(menu: menu, quantity: quantity, notes: notes));
    }
    notifyListeners();
  }

  void removeItem(String menuId) {
    _items.removeWhere((item) => item.menu.id == menuId);
    notifyListeners();
  }

  void updateQuantity(String menuId, int quantity) {
    if (quantity <= 0) {
      removeItem(menuId);
      return;
    }

    final index = _items.indexWhere((item) => item.menu.id == menuId);
    if (index >= 0) {
      _items[index].quantity = quantity;
      notifyListeners();
    }
  }

  void updateNotes(String menuId, String? notes) {
    final index = _items.indexWhere((item) => item.menu.id == menuId);
    if (index >= 0) {
      _items[index].notes = notes;
      notifyListeners();
    }
  }

  void clear() {
    _items.clear();
    notifyListeners();
  }

  List<OrderItem> toOrderItems() {
    return _items.map((item) {
      return OrderItem(
        menuId: item.menu.id,
        menuName: item.menu.name,
        price: item.menu.price,
        quantity: item.quantity,
        notes: item.notes,
      );
    }).toList();
  }
}


