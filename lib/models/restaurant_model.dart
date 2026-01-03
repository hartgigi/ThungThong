class RestaurantModel {
  final String id;
  final String name;
  final String? description;
  final String? imageUrl;
  final String ownerId;
  final DateTime createdAt;

  RestaurantModel({
    required this.id,
    required this.name,
    this.description,
    this.imageUrl,
    required this.ownerId,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'description': description,
      'imageUrl': imageUrl,
      'ownerId': ownerId,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory RestaurantModel.fromMap(Map<String, dynamic> map) {
    return RestaurantModel(
      id: map['id'] ?? '',
      name: map['name'] ?? '',
      description: map['description'],
      imageUrl: map['imageUrl'],
      ownerId: map['ownerId'] ?? '',
      createdAt: DateTime.parse(map['createdAt']),
    );
  }
}



