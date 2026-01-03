import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../models/shared_post_model.dart';
import '../../models/post_model.dart';
import '../../models/user_model.dart';

class SharedPostsScreen extends StatelessWidget {
  const SharedPostsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;

    if (user == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('โพสต์ที่แชร์')),
        body: const Center(child: Text('กรุณาเข้าสู่ระบบก่อน')),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('โพสต์ที่แชร์')),
      body: StreamBuilder<List<SharedPostModel>>(
        stream: DatabaseService().getSharedPostsByUser(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(child: Text('เกิดข้อผิดพลาด: ${snapshot.error}'));
          }

          final sharedPosts = snapshot.data ?? [];

          if (sharedPosts.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.share, size: 64, color: Colors.grey),
                  const SizedBox(height: 16),
                  const Text('ยังไม่มีโพสต์ที่แชร์'),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: sharedPosts.length,
            itemBuilder: (context, index) {
              return SharedPostCard(sharedPost: sharedPosts[index]);
            },
          );
        },
      ),
    );
  }
}

class SharedPostCard extends StatelessWidget {
  final SharedPostModel sharedPost;

  const SharedPostCard({super.key, required this.sharedPost});

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<PostModel?>(
      future: DatabaseService().getPostById(sharedPost.originalPostId),
      builder: (context, postSnapshot) {
        if (postSnapshot.connectionState == ConnectionState.waiting) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16.0),
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }

        final originalPost = postSnapshot.data;

        if (originalPost == null) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  StreamBuilder<UserModel?>(
                    stream: DatabaseService().getUserStream(sharedPost.userId),
                    builder: (context, userSnapshot) {
                      final user = userSnapshot.data;
                      return Row(
                        children: [
                          CircleAvatar(
                            radius: 20,
                            backgroundImage:
                                user?.photoUrl != null &&
                                    user!.photoUrl!.isNotEmpty
                                ? CachedNetworkImageProvider(user.photoUrl!)
                                : null,
                            child:
                                user?.photoUrl == null ||
                                    user!.photoUrl!.isEmpty
                                ? const Icon(Icons.person)
                                : null,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  user?.displayName ?? 'ผู้ใช้',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                Text(
                                  _formatDate(sharedPost.sharedAt),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  const Text('โพสต์นี้ถูกลบไปแล้ว'),
                ],
              ),
            ),
          );
        }

        return Card(
          margin: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header - ผู้ที่แชร์
                StreamBuilder<UserModel?>(
                  stream: DatabaseService().getUserStream(sharedPost.userId),
                  builder: (context, userSnapshot) {
                    final user = userSnapshot.data;
                    return Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundImage:
                              user?.photoUrl != null &&
                                  user!.photoUrl!.isNotEmpty
                              ? CachedNetworkImageProvider(user.photoUrl!)
                              : null,
                          child:
                              user?.photoUrl == null || user!.photoUrl!.isEmpty
                              ? const Icon(Icons.person)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    user?.displayName ?? 'ผู้ใช้',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  const Icon(
                                    Icons.share,
                                    size: 16,
                                    color: Colors.grey,
                                  ),
                                ],
                              ),
                              Text(
                                _formatDate(sharedPost.sharedAt),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                // ข้อความที่เพิ่มตอนแชร์
                if (sharedPost.comment != null) ...[
                  const SizedBox(height: 12),
                  Text(
                    sharedPost.comment!,
                    style: const TextStyle(fontSize: 15),
                  ),
                ],
                const SizedBox(height: 12),
                // โพสต์ต้นฉบับ (Facebook-like embedded post)
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey[300]!),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header ของโพสต์ต้นฉบับ
                      Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: StreamBuilder<UserModel?>(
                          stream: DatabaseService().getUserStream(
                            originalPost.userId,
                          ),
                          builder: (context, originalUserSnapshot) {
                            final originalUser = originalUserSnapshot.data;
                            return Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundImage:
                                      originalUser?.photoUrl != null &&
                                          originalUser!.photoUrl!.isNotEmpty
                                      ? CachedNetworkImageProvider(
                                          originalUser.photoUrl!,
                                        )
                                      : null,
                                  child:
                                      originalUser?.photoUrl == null ||
                                          originalUser!.photoUrl!.isEmpty
                                      ? const Icon(Icons.person, size: 16)
                                      : null,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        originalUser?.displayName ?? 'ผู้ใช้',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      Text(
                                        _formatDate(originalPost.createdAt),
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: Colors.grey,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),
                      ),
                      // Content ของโพสต์ต้นฉบับ
                      if (originalPost.content.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12.0),
                          child: Text(
                            originalPost.content,
                            style: const TextStyle(fontSize: 14),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      // รูปภาพของโพสต์ต้นฉบับ
                      if (originalPost.imageUrls.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        SizedBox(
                          height: 150,
                          child: ListView.builder(
                            scrollDirection: Axis.horizontal,
                            itemCount: originalPost.imageUrls.length,
                            itemBuilder: (context, index) {
                              return Padding(
                                padding: EdgeInsets.only(
                                  left: 12.0,
                                  right:
                                      index == originalPost.imageUrls.length - 1
                                      ? 12.0
                                      : 0,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: CachedNetworkImage(
                                    imageUrl: originalPost.imageUrls[index],
                                    width: 150,
                                    height: 150,
                                    fit: BoxFit.cover,
                                    placeholder: (context, url) => Container(
                                      width: 150,
                                      height: 150,
                                      color: Colors.grey[300],
                                      child: const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    ),
                                    errorWidget: (context, url, error) =>
                                        Container(
                                          width: 150,
                                          height: 150,
                                          color: Colors.grey[300],
                                          child: const Icon(Icons.error),
                                        ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                      // Actions ของโพสต์ต้นฉบับ
                      Padding(
                        padding: const EdgeInsets.all(12.0),
                        child: Row(
                          children: [
                            Icon(
                              Icons.favorite,
                              size: 16,
                              color: Colors.grey[600],
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${originalPost.likes.length}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Icon(
                              Icons.comment,
                              size: 16,
                              color: Colors.grey[600],
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${originalPost.comments.length}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                            const SizedBox(width: 16),
                            Icon(
                              Icons.share,
                              size: 16,
                              color: Colors.grey[600],
                            ),
                            const SizedBox(width: 4),
                            Text(
                              '${originalPost.shares.length}',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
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
