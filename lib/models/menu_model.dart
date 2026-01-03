import 'menu_stock_ingredient_model.dart';

class MenuModel {
  final String id;
  final String restaurantId;
  final String name;
  final String? description;
  final double price;
  final String? imageUrl;
  final String? category;
  final bool isAvailable;
  final DateTime createdAt;
  final List<MenuStockIngredient> stockIngredients; // วัตถุดิบที่ใช้ในเมนู

  MenuModel({
    required this.id,
    required this.restaurantId,
    required this.name,
    this.description,
    required this.price,
    this.imageUrl,
    this.category,
    this.isAvailable = true,
    required this.createdAt,
    this.stockIngredients = const [],
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'restaurantId': restaurantId,
      'name': name,
      'description': description,
      'price': price,
      'imageUrl': imageUrl,
      'category': category,
      'isAvailable': isAvailable,
      'createdAt': createdAt.toIso8601String(),
      'stockIngredients': stockIngredients.map((ing) => ing.toMap()).toList(),
    };
  }

  factory MenuModel.fromMap(Map<String, dynamic> map) {
    return MenuModel(
      id: map['id'] ?? '',
      restaurantId: map['restaurantId'] ?? '',
      name: map['name'] ?? '',
      description: map['description'],
      price: (map['price'] ?? 0).toDouble(),
      imageUrl: map['imageUrl'],
      category: map['category'],
      isAvailable: map['isAvailable'] ?? true,
      createdAt: DateTime.parse(map['createdAt']),
      stockIngredients:
          (map['stockIngredients'] as List<dynamic>?)
              ?.map(
                (ing) =>
                    MenuStockIngredient.fromMap(ing as Map<String, dynamic>),
              )
              .toList() ??
          [],
    );
  }

  MenuModel copyWith({
    String? id,
    String? restaurantId,
    String? name,
    String? description,
    double? price,
    String? imageUrl,
    String? category,
    bool? isAvailable,
    DateTime? createdAt,
    List<MenuStockIngredient>? stockIngredients,
  }) {
    return MenuModel(
      id: id ?? this.id,
      restaurantId: restaurantId ?? this.restaurantId,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      imageUrl: imageUrl ?? this.imageUrl,
      category: category ?? this.category,
      isAvailable: isAvailable ?? this.isAvailable,
      createdAt: createdAt ?? this.createdAt,
      stockIngredients: stockIngredients ?? this.stockIngredients,
    );
  }
}
