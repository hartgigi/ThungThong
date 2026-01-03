import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../services/user_cache_service.dart';
import '../../models/post_model.dart';
import '../../models/user_model.dart';
import '../../models/shared_post_model.dart';

class PostCard extends StatefulWidget {
  final PostModel post;

  const PostCard({super.key, required this.post});

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  bool _isLiked = false;
  bool _isShared = false;
  bool _isLoading = false;
  bool _showAllComments = false;
  bool _showComments = false;
  String? _currentUserId; // Cache user ID to avoid BuildContext across async gaps
  final UserCacheService _userCacheService = UserCacheService();

  // Cache for formatted dates
  final Map<DateTime, String> _dateFormatCache = {};

  @override
  void initState() {
    super.initState();
    // Cache user ID in initState to avoid BuildContext issues
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        _currentUserId = authProvider.user?.uid;
        _updateState(widget.post);
      }
    });
  }


  void _updateState(PostModel post) {
    final userId = _currentUserId ?? '';
    _isLiked = post.likes.contains(userId);
    _isShared = post.shares.contains(userId);
  }

  Future<void> _toggleLike(PostModel post) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.user?.uid;

    if (userId == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      if (_isLiked) {
        await DatabaseService().unlikePost(post.id, userId);
      } else {
        await DatabaseService().likePost(post.id, userId);
      }
      setState(() {
        _isLiked = !_isLiked;
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _sharePost(PostModel post) async {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final userId = authProvider.user?.uid;

    if (userId == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      if (_isShared) {
        // ยกเลิกการแชร์ (จะลบ shared post อัตโนมัติ)
        await DatabaseService().unsharePost(post.id, userId);

        setState(() {
          _isShared = false;
        });

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('ยกเลิกการแชร์แล้ว')));
        }
      } else {
        // แชร์โพสต์
        await _showShareDialog(userId, post);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _showShareDialog(String userId, PostModel post) async {
    final commentController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('แชร์โพสต์'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('เพิ่มข้อความของคุณ (ไม่บังคับ)'),
            const SizedBox(height: 12),
            TextField(
              controller: commentController,
              decoration: const InputDecoration(
                hintText: 'เขียนอะไรบางอย่าง...',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
              autofocus: true,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('ยกเลิก'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('แชร์'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        // เพิ่ม userId ลงใน shares list
        await DatabaseService().sharePost(post.id, userId);

        // สร้าง shared post
        final sharedPostId = DateTime.now().millisecondsSinceEpoch.toString();
        final sharedPost = SharedPostModel(
          id: sharedPostId,
          userId: userId,
          originalPostId: post.id,
          comment: commentController.text.trim().isEmpty
              ? null
              : commentController.text.trim(),
          sharedAt: DateTime.now(),
        );
        await DatabaseService().createSharedPost(sharedPost);

        setState(() {
          _isShared = true;
        });

        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(const SnackBar(content: Text('แชร์โพสต์แล้ว')));
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
          );
        }
      }
    }
  }

  Future<void> _addComment(PostModel post) async {
    final textController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('เพิ่มคอมเมนท์'),
        content: TextField(
          controller: textController,
          decoration: const InputDecoration(
            hintText: 'เขียนคอมเมนท์...',
            border: OutlineInputBorder(),
          ),
          maxLines: 3,
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('ยกเลิก'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('โพสต์'),
          ),
        ],
      ),
    );

    if (confirmed == true && textController.text.trim().isNotEmpty) {
      if (!mounted) return;
      try {
        final authProvider = Provider.of<AuthProvider>(context, listen: false);
        final userId = authProvider.user?.uid;

        if (userId == null) return;

        final comment = CommentModel(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          userId: userId,
          content: textController.text.trim(),
          createdAt: DateTime.now(),
        );

        await DatabaseService().addComment(post.id, comment);
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('เพิ่มคอมเมนท์แล้ว')),
        );
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: StreamBuilder<PostModel?>(
        stream: DatabaseService().getPostStream(widget.post.id),
        builder: (context, postSnapshot) {
          final post = postSnapshot.data ?? widget.post;
          // Update state when post changes (optimized - only update if actually changed)
          if (postSnapshot.hasData && mounted) {
            // Update state synchronously to avoid BuildContext issues
            final userId = _currentUserId ?? '';
            final newIsLiked = post.likes.contains(userId);
            final newIsShared = post.shares.contains(userId);
            
            // Only update state if values actually changed
            if (newIsLiked != _isLiked || newIsShared != _isShared) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  setState(() {
                    _isLiked = newIsLiked;
                    _isShared = newIsShared;
                  });
                }
              });
            }
          }

          return Card(
          margin: const EdgeInsets.only(bottom: 16),
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header with user info - use cached user service
                StreamBuilder<UserModel?>(
                  stream: _userCacheService.getUserStream(post.userId),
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
                              Text(
                                user?.displayName ?? 'ผู้ใช้',
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              Row(
                                children: [
                                  Text(
                                    _formatDate(post.createdAt),
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey,
                                    ),
                                  ),
                                  if (post.province != null) ...[
                                    const Text(
                                      ' • ',
                                      style: TextStyle(color: Colors.grey),
                                    ),
                                    Text(
                                      post.province!,
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    );
                  },
                ),
                const SizedBox(height: 12),
                // Content
                Text(post.content, style: const TextStyle(fontSize: 15)),
                // Images - แสดงแบบ Facebook (เต็มความกว้าง)
                if (post.imageUrls.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  if (post.imageUrls.length == 1)
                    // รูปเดียว: แสดงเต็มความกว้าง
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: CachedNetworkImage(
                        imageUrl: post.imageUrls[0],
                        width: double.infinity,
                        fit: BoxFit.contain,
                        memCacheWidth: 800,
                        memCacheHeight: 800,
                        maxWidthDiskCache: 1200,
                        maxHeightDiskCache: 1200,
                        placeholder: (context, url) => Container(
                          width: double.infinity,
                          height: 300,
                          color: Colors.grey[300],
                          child: const Center(
                            child: CircularProgressIndicator(),
                          ),
                        ),
                        errorWidget: (context, url, error) => Container(
                          width: double.infinity,
                          height: 300,
                          color: Colors.grey[300],
                          child: const Icon(Icons.error, size: 50),
                        ),
                      ),
                    )
                  else if (post.imageUrls.length == 2)
                    // 2 รูป: แสดง 2 คอลัมน์
                    Row(
                      children: [
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(right: 4.0),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: CachedNetworkImage(
                                imageUrl: post.imageUrls[0],
                                height: 250,
                                fit: BoxFit.cover,
                                memCacheWidth: 400,
                                memCacheHeight: 250,
                                maxWidthDiskCache: 800,
                                maxHeightDiskCache: 500,
                                placeholder: (context, url) => Container(
                                  height: 250,
                                  color: Colors.grey[300],
                                  child: const Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                                errorWidget: (context, url, error) => Container(
                                  height: 250,
                                  color: Colors.grey[300],
                                  child: const Icon(Icons.error),
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.only(left: 4.0),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: CachedNetworkImage(
                                imageUrl: post.imageUrls[1],
                                height: 250,
                                fit: BoxFit.cover,
                                memCacheWidth: 400,
                                memCacheHeight: 250,
                                maxWidthDiskCache: 800,
                                maxHeightDiskCache: 500,
                                placeholder: (context, url) => Container(
                                  height: 250,
                                  color: Colors.grey[300],
                                  child: const Center(
                                    child: CircularProgressIndicator(),
                                  ),
                                ),
                                errorWidget: (context, url, error) => Container(
                                  height: 250,
                                  color: Colors.grey[300],
                                  child: const Icon(Icons.error),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  else if (post.imageUrls.length == 3)
                    // 3 รูป: รูปแรกใหญ่, 2 รูปหลังเล็ก
                    Column(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: CachedNetworkImage(
                            imageUrl: post.imageUrls[0],
                            width: double.infinity,
                            height: 300,
                            fit: BoxFit.cover,
                            memCacheWidth: 800,
                            memCacheHeight: 300,
                            maxWidthDiskCache: 1200,
                            maxHeightDiskCache: 900,
                            placeholder: (context, url) => Container(
                              width: double.infinity,
                              height: 300,
                              color: Colors.grey[300],
                              child: const Center(
                                child: CircularProgressIndicator(),
                              ),
                            ),
                            errorWidget: (context, url, error) => Container(
                              width: double.infinity,
                              height: 300,
                              color: Colors.grey[300],
                              child: const Icon(Icons.error, size: 50),
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(right: 4.0),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: CachedNetworkImage(
                                    imageUrl: post.imageUrls[1],
                                    height: 150,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 300,
                                    memCacheHeight: 150,
                                    maxWidthDiskCache: 600,
                                    maxHeightDiskCache: 300,
                                    placeholder: (context, url) => Container(
                                      height: 150,
                                      color: Colors.grey[300],
                                      child: const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    ),
                                    errorWidget: (context, url, error) =>
                                        Container(
                                          height: 150,
                                          color: Colors.grey[300],
                                          child: const Icon(Icons.error),
                                        ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(left: 4.0),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: CachedNetworkImage(
                                    imageUrl: post.imageUrls[2],
                                    height: 150,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 300,
                                    memCacheHeight: 150,
                                    maxWidthDiskCache: 600,
                                    maxHeightDiskCache: 300,
                                    placeholder: (context, url) => Container(
                                      height: 150,
                                      color: Colors.grey[300],
                                      child: const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    ),
                                    errorWidget: (context, url, error) =>
                                        Container(
                                          height: 150,
                                          color: Colors.grey[300],
                                          child: const Icon(Icons.error),
                                        ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    )
                  else
                    // 4+ รูป: แสดงแบบ grid 2x2 และแสดงจำนวนรูปที่เหลือ
                    Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  right: 4.0,
                                  bottom: 4.0,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: CachedNetworkImage(
                                    imageUrl: post.imageUrls[0],
                                    height: 200,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 400,
                                    memCacheHeight: 200,
                                    maxWidthDiskCache: 800,
                                    maxHeightDiskCache: 400,
                                    placeholder: (context, url) => Container(
                                      height: 200,
                                      color: Colors.grey[300],
                                      child: const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    ),
                                    errorWidget: (context, url, error) =>
                                        Container(
                                          height: 200,
                                          color: Colors.grey[300],
                                          child: const Icon(Icons.error),
                                        ),
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  left: 4.0,
                                  bottom: 4.0,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: CachedNetworkImage(
                                    imageUrl: post.imageUrls[1],
                                    height: 200,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 400,
                                    memCacheHeight: 200,
                                    maxWidthDiskCache: 800,
                                    maxHeightDiskCache: 400,
                                    placeholder: (context, url) => Container(
                                      height: 200,
                                      color: Colors.grey[300],
                                      child: const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    ),
                                    errorWidget: (context, url, error) =>
                                        Container(
                                          height: 200,
                                          color: Colors.grey[300],
                                          child: const Icon(Icons.error),
                                        ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  right: 4.0,
                                  top: 4.0,
                                ),
                                child: Stack(
                                  children: [
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: CachedNetworkImage(
                                        imageUrl: post.imageUrls[2],
                                        height: 200,
                                        fit: BoxFit.cover,
                                        memCacheWidth: 400,
                                        memCacheHeight: 200,
                                        maxWidthDiskCache: 800,
                                        maxHeightDiskCache: 400,
                                        placeholder: (context, url) =>
                                            Container(
                                              height: 200,
                                              color: Colors.grey[300],
                                              child: const Center(
                                                child:
                                                    CircularProgressIndicator(),
                                              ),
                                            ),
                                        errorWidget: (context, url, error) =>
                                            Container(
                                              height: 200,
                                              color: Colors.grey[300],
                                              child: const Icon(Icons.error),
                                            ),
                                      ),
                                    ),
                                    if (post.imageUrls.length > 4)
                                      Container(
                                        height: 200,
                                        decoration: BoxDecoration(
                                          color: Colors.black54,
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                        ),
                                        child: Center(
                                          child: Text(
                                            '+${post.imageUrls.length - 4}',
                                            style: const TextStyle(
                                              color: Colors.white,
                                              fontSize: 32,
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(
                                  left: 4.0,
                                  top: 4.0,
                                ),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: CachedNetworkImage(
                                    imageUrl: post.imageUrls[3],
                                    height: 200,
                                    fit: BoxFit.cover,
                                    memCacheWidth: 400,
                                    memCacheHeight: 200,
                                    maxWidthDiskCache: 800,
                                    maxHeightDiskCache: 400,
                                    placeholder: (context, url) => Container(
                                      height: 200,
                                      color: Colors.grey[300],
                                      child: const Center(
                                        child: CircularProgressIndicator(),
                                      ),
                                    ),
                                    errorWidget: (context, url, error) =>
                                        Container(
                                          height: 200,
                                          color: Colors.grey[300],
                                          child: const Icon(Icons.error),
                                        ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                ],
                const SizedBox(height: 12),
                // Actions
                Row(
                  children: [
                    IconButton(
                      icon: Icon(
                        _isLiked ? Icons.favorite : Icons.favorite_border,
                        color: _isLiked ? Colors.red : null,
                      ),
                      onPressed: _isLoading ? null : () => _toggleLike(post),
                    ),
                    Text('${post.likes.length}'),
                    const SizedBox(width: 16),
                    IconButton(
                      icon: const Icon(Icons.comment),
                      onPressed: () {
                        setState(() {
                          _showComments = !_showComments;
                        });
                      },
                      onLongPress: () {
                        _addComment(post);
                      },
                    ),
                    Text('${post.comments.length}'),
                    const SizedBox(width: 16),
                    IconButton(
                      icon: Icon(
                        _isShared ? Icons.share : Icons.share_outlined,
                        color: _isShared ? Colors.deepOrange : null,
                      ),
                      onPressed: _isLoading ? null : () => _sharePost(post),
                    ),
                    Text('${post.shares.length}'),
                  ],
                ),
                // Comments - แสดงเมื่อกด icon comment
                if (_showComments && post.comments.isNotEmpty) ...[
                  const Divider(),
                  const SizedBox(height: 8),
                  const Text(
                    'คอมเมนท์',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  Builder(
                    builder: (context) {
                      final commentsToShow = _showAllComments
                          ? post.comments
                          : post.comments.take(3).toList();
                      final remainingCount = post.comments.length - 3;

                      return Column(
                        children: [
                          ...commentsToShow.map((comment) {
                            // Use cached user service for comment authors
                            final cachedUser = _userCacheService.getCachedUser(comment.userId);
                            
                            return FutureBuilder<UserModel?>(
                              future: cachedUser != null 
                                  ? Future.value(cachedUser)
                                  : _userCacheService.getUserStream(comment.userId).first,
                              builder: (context, commentUserSnapshot) {
                                final commentUser = commentUserSnapshot.data;

                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 8.0),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      CircleAvatar(
                                        radius: 12,
                                        backgroundImage:
                                            commentUser?.photoUrl != null &&
                                                commentUser!
                                                    .photoUrl!
                                                    .isNotEmpty
                                            ? CachedNetworkImageProvider(
                                                commentUser.photoUrl!,
                                              )
                                            : null,
                                        child:
                                            commentUser?.photoUrl == null ||
                                                commentUser!.photoUrl!.isEmpty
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
                                              commentUser?.displayName ??
                                                  'ผู้ใช้',
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                            Text(
                                              comment.content,
                                              style: const TextStyle(
                                                fontSize: 14,
                                              ),
                                            ),
                                            Text(
                                              _formatDate(comment.createdAt),
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            );
                          }),
                          // ปุ่มดูเพิ่มเติม
                          if (!_showAllComments && post.comments.length > 3)
                            Padding(
                              padding: const EdgeInsets.only(top: 8.0),
                              child: InkWell(
                                onTap: () {
                                  setState(() {
                                    _showAllComments = true;
                                  });
                                },
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 4.0,
                                  ),
                                  child: Text(
                                    'ดูเพิ่มเติม ($remainingCount คอมเมนท์)',
                                    style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 14,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  // Text field สำหรับเพิ่มคอมเมนท์
                  const SizedBox(height: 12),
                  _buildCommentInput(post),
                ],
              ],
            ),
          ),
        );
      },
      ),
    );
  }

  Widget _buildCommentInput(PostModel post) {
    final textController = TextEditingController();

    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: textController,
            decoration: InputDecoration(
              hintText: 'เขียนคอมเมนท์...',
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              isDense: true,
            ),
            onSubmitted: (value) async {
              if (value.trim().isNotEmpty) {
                await _submitComment(post, value.trim());
                textController.clear();
              }
            },
          ),
        ),
        const SizedBox(width: 8),
        IconButton(
          icon: const Icon(Icons.send),
          onPressed: () async {
            if (textController.text.trim().isNotEmpty) {
              await _submitComment(post, textController.text.trim());
              textController.clear();
            }
          },
        ),
      ],
    );
  }

  Future<void> _submitComment(PostModel post, String content) async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final userId = authProvider.user?.uid;

      if (userId == null) return;

      final comment = CommentModel(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        userId: userId,
        content: content,
        createdAt: DateTime.now(),
      );

      await DatabaseService().addComment(post.id, comment);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('เพิ่มคอมเมนท์แล้ว')),
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceAll('Exception: ', ''))),
        );
      }
    }
  }

  String _formatDate(DateTime date) {
    // Use cache for formatted dates (only cache for same minute to avoid stale data)
    final dateKey = DateTime(date.year, date.month, date.day, date.hour, date.minute);
    if (_dateFormatCache.containsKey(dateKey)) {
      return _dateFormatCache[dateKey]!;
    }

    final now = DateTime.now();
    final difference = now.difference(date);

    String formatted;
    if (difference.inDays > 0) {
      formatted = '${difference.inDays} วันที่แล้ว';
    } else if (difference.inHours > 0) {
      formatted = '${difference.inHours} ชั่วโมงที่แล้ว';
    } else if (difference.inMinutes > 0) {
      formatted = '${difference.inMinutes} นาทีที่แล้ว';
    } else {
      formatted = 'เมื่อสักครู่';
    }

    // Cache for 1 minute
    _dateFormatCache[dateKey] = formatted;
    if (_dateFormatCache.length > 100) {
      // Limit cache size
      _dateFormatCache.remove(_dateFormatCache.keys.first);
    }

    return formatted;
  }
}
