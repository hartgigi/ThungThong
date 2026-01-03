class PostModel {
  final String id;
  final String userId;
  final String? restaurantId;
  final String content;
  final List<String> imageUrls;
  final List<String> likes;
  final List<CommentModel> comments;
  final List<String> shares; // รายชื่อ userId ที่แชร์
  final String? province; // จังหวัด
  final DateTime createdAt;

  PostModel({
    required this.id,
    required this.userId,
    this.restaurantId,
    required this.content,
    this.imageUrls = const [],
    this.likes = const [],
    this.comments = const [],
    this.shares = const [],
    this.province,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'restaurantId': restaurantId,
      'content': content,
      'imageUrls': imageUrls,
      'likes': likes,
      'comments': comments.map((c) => c.toMap()).toList(),
      'shares': shares,
      'province': province,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory PostModel.fromMap(Map<String, dynamic> map) {
    return PostModel(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      restaurantId: map['restaurantId'],
      content: map['content'] ?? '',
      imageUrls: List<String>.from(map['imageUrls'] ?? []),
      likes: List<String>.from(map['likes'] ?? []),
      comments: (map['comments'] as List<dynamic>?)
              ?.map((c) => CommentModel.fromMap(c as Map<String, dynamic>))
              .toList() ??
          [],
      shares: List<String>.from(map['shares'] ?? []),
      province: map['province'],
      createdAt: DateTime.parse(map['createdAt']),
    );
  }
}

class CommentModel {
  final String id;
  final String userId;
  final String content;
  final DateTime createdAt;

  CommentModel({
    required this.id,
    required this.userId,
    required this.content,
    required this.createdAt,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'content': content,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CommentModel.fromMap(Map<String, dynamic> map) {
    return CommentModel(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      content: map['content'] ?? '',
      createdAt: DateTime.parse(map['createdAt']),
    );
  }
}


