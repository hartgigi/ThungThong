class SharedPostModel {
  final String id;
  final String userId; // ผู้ที่แชร์
  final String originalPostId; // ID ของโพสต์ต้นฉบับ
  final String? comment; // ข้อความที่เพิ่มตอนแชร์
  final DateTime sharedAt;

  SharedPostModel({
    required this.id,
    required this.userId,
    required this.originalPostId,
    this.comment,
    required this.sharedAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'originalPostId': originalPostId,
      'comment': comment,
      'sharedAt': sharedAt.toIso8601String(),
    };
  }

  factory SharedPostModel.fromMap(Map<String, dynamic> map) {
    return SharedPostModel(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      originalPostId: map['originalPostId'] ?? '',
      comment: map['comment'],
      sharedAt: DateTime.parse(map['sharedAt']),
    );
  }
}


