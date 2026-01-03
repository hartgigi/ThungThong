class FeedNotificationModel {
  final String id;
  final String userId; // ผู้ใช้ที่ได้รับ notification
  final String postId;
  final String actorId; // ผู้ใช้ที่ทำ action (like, comment, share)
  final String? actorName;
  final String? actorImageUrl;
  final FeedNotificationType type; // like, comment, share
  final String? commentId; // สำหรับ comment notification
  final String? commentContent; // สำหรับ comment notification
  final DateTime createdAt;
  final bool isRead;

  FeedNotificationModel({
    required this.id,
    required this.userId,
    required this.postId,
    required this.actorId,
    this.actorName,
    this.actorImageUrl,
    required this.type,
    this.commentId,
    this.commentContent,
    required this.createdAt,
    this.isRead = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'userId': userId,
      'postId': postId,
      'actorId': actorId,
      'actorName': actorName,
      'actorImageUrl': actorImageUrl,
      'type': type.toString().split('.').last,
      'commentId': commentId,
      'commentContent': commentContent,
      'createdAt': createdAt.toIso8601String(),
      'isRead': isRead,
    };
  }

  factory FeedNotificationModel.fromMap(Map<String, dynamic> map) {
    return FeedNotificationModel(
      id: map['id'] ?? '',
      userId: map['userId'] ?? '',
      postId: map['postId'] ?? '',
      actorId: map['actorId'] ?? '',
      actorName: map['actorName'],
      actorImageUrl: map['actorImageUrl'],
      type: FeedNotificationType.values.firstWhere(
        (e) => e.toString().split('.').last == map['type'],
        orElse: () => FeedNotificationType.like,
      ),
      commentId: map['commentId'],
      commentContent: map['commentContent'],
      createdAt: DateTime.parse(map['createdAt']),
      isRead: map['isRead'] ?? false,
    );
  }
}

enum FeedNotificationType {
  like,
  comment,
  share,
}

