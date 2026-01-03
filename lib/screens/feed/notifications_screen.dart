import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../models/feed_notification_model.dart';

class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('การแจ้งเตือน')),
        body: const Center(child: Text('กรุณาเข้าสู่ระบบ')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('การแจ้งเตือน'),
        actions: [
          StreamBuilder<int>(
            stream: DatabaseService().getUnreadFeedNotificationCount(user.uid),
            builder: (context, snapshot) {
              final unreadCount = snapshot.data ?? 0;
              if (unreadCount == 0) {
                return const SizedBox.shrink();
              }
              return IconButton(
                icon: Badge(
                  label: Text('$unreadCount'),
                  child: const Icon(Icons.mark_email_read),
                ),
                onPressed: () async {
                  try {
                    await DatabaseService().markAllFeedNotificationsAsRead(user.uid);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('ทำเครื่องหมายว่าอ่านทั้งหมดแล้ว')),
                      );
                    }
                  } catch (e) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('เกิดข้อผิดพลาด: ${e.toString()}')),
                      );
                    }
                  }
                },
                tooltip: 'ทำเครื่องหมายว่าอ่านทั้งหมด',
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<FeedNotificationModel>>(
        stream: DatabaseService().getFeedNotifications(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('เกิดข้อผิดพลาด: ${snapshot.error}'),
            );
          }

          final notifications = snapshot.data ?? [];

          if (notifications.isEmpty) {
            return const Center(
              child: Text('ยังไม่มีการแจ้งเตือน'),
            );
          }

          return ListView.builder(
            itemCount: notifications.length,
            itemBuilder: (context, index) {
              final notification = notifications[index];
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: notification.isRead
                      ? Colors.grey[300]
                      : Colors.deepOrange,
                  child: Icon(
                    _getNotificationIcon(notification.type.toString().split('.').last),
                    color: notification.isRead ? Colors.grey[600] : Colors.white,
                  ),
                ),
                title: Text(
                  _getNotificationTitle(notification),
                  style: TextStyle(
                    fontWeight: notification.isRead
                        ? FontWeight.normal
                        : FontWeight.bold,
                  ),
                ),
                subtitle: Text(_getNotificationBody(notification)),
                trailing: Text(
                  _formatDate(notification.createdAt),
                  style: TextStyle(
                    fontSize: 12,
                    color: Colors.grey[600],
                  ),
                ),
                onTap: () async {
                  if (!notification.isRead) {
                    try {
                      await DatabaseService()
                          .markFeedNotificationAsRead(notification.id);
                    } catch (e) {
                      debugPrint('Error marking notification as read: $e');
                    }
                  }
                },
              );
            },
          );
        },
      ),
    );
  }

  IconData _getNotificationIcon(String type) {
    switch (type) {
      case 'like':
        return Icons.favorite;
      case 'comment':
        return Icons.comment;
      case 'share':
        return Icons.share;
      default:
        return Icons.notifications;
    }
  }

  String _getNotificationTitle(FeedNotificationModel notification) {
    final actorName = notification.actorName ?? 'ใครบางคน';
    switch (notification.type) {
      case FeedNotificationType.like:
        return '$actorName กดไลค์โพสต์ของคุณ';
      case FeedNotificationType.comment:
        return '$actorName คอมเมนท์โพสต์ของคุณ';
      case FeedNotificationType.share:
        return '$actorName แชร์โพสต์ของคุณ';
    }
  }

  String _getNotificationBody(FeedNotificationModel notification) {
    if (notification.type == FeedNotificationType.comment &&
        notification.commentContent != null) {
      final content = notification.commentContent!;
      return content.length > 50 ? '${content.substring(0, 50)}...' : content;
    }
    return '';
  }

  String _formatDate(DateTime date) {
    final now = DateTime.now();
    final difference = now.difference(date);

    if (difference.inDays > 0) {
      return '${difference.inDays} วันที่แล้ว';
    } else if (difference.inHours > 0) {
      return '${difference.inHours} ชั่วโมงที่แล้ว';
    } else if (difference.inMinutes > 0) {
      return '${difference.inMinutes} นาทีที่แล้ว';
    } else {
      return 'เมื่อสักครู่';
    }
  }
}

