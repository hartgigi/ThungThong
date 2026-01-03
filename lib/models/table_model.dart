class TableModel {
  final String id;
  final String restaurantId;
  final String tableNumber;
  final String qrCodeData;
  final List<String> menuIds;
  final DateTime createdAt;

  TableModel({
    required this.id,
    required this.restaurantId,
    required this.tableNumber,
    required this.qrCodeData,
    required this.menuIds,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'restaurantId': restaurantId,
      'tableNumber': tableNumber,
      'qrCodeData': qrCodeData,
      'menuIds': menuIds,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory TableModel.fromMap(Map<String, dynamic> map) {
    return TableModel(
      id: map['id'] ?? '',
      restaurantId: map['restaurantId'] ?? '',
      tableNumber: map['tableNumber'] ?? '',
      qrCodeData: map['qrCodeData'] ?? '',
      menuIds: List<String>.from(map['menuIds'] ?? []),
      createdAt: DateTime.parse(map['createdAt']),
    );
  }
}



