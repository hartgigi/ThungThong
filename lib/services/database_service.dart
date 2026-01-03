import 'package:flutter/foundation.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'dart:io';
import '../models/restaurant_model.dart';
import '../models/table_model.dart';
import '../models/menu_model.dart';
import '../models/post_model.dart';
import '../models/user_model.dart';
import '../models/shared_post_model.dart';
import '../models/order_model.dart';
import '../models/feed_notification_model.dart';
import '../models/stock_item_model.dart';
import 'notification_service.dart';
import 'network_service.dart';
import 'resilient_stream.dart';
import '../utils/image_optimizer.dart';
import 'order_event_service.dart';

class DatabaseService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // Restaurant methods
  Future<String> createRestaurant(RestaurantModel restaurant) async {
    try {
      // ใช้ .set() เพื่อใช้ id ที่กำหนดเอง
      await _firestore
          .collection('restaurants')
          .doc(restaurant.id)
          .set(restaurant.toMap());
      return restaurant.id;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการสร้างร้าน: $e');
    }
  }

  Future<RestaurantModel?> getRestaurant(String restaurantId) async {
    try {
      final doc = await _firestore
          .collection('restaurants')
          .doc(restaurantId)
          .get();
      if (doc.exists) {
        return RestaurantModel.fromMap({'id': doc.id, ...doc.data()!});
      }
      return null;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลร้าน: $e');
    }
  }

  // Real-time stream สำหรับ restaurant data (sync ข้อมูลระหว่างหลายเครื่อง)
  Stream<RestaurantModel?> streamRestaurant(String restaurantId) {
    return _firestore
        .collection('restaurants')
        .doc(restaurantId)
        .snapshots()
        .map((doc) {
          if (doc.exists && doc.data() != null) {
            return RestaurantModel.fromMap({'id': doc.id, ...doc.data()!});
          }
          return null;
        });
  }

  Future<void> updateRestaurant(RestaurantModel restaurant) async {
    try {
      await _firestore
          .collection('restaurants')
          .doc(restaurant.id)
          .update(restaurant.toMap());
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปเดตร้าน: $e');
    }
  }

  Stream<List<RestaurantModel>> getRestaurantsByOwner(String ownerId) {
    return _firestore
        .collection('restaurants')
        .where('ownerId', isEqualTo: ownerId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map(
                (doc) => RestaurantModel.fromMap({'id': doc.id, ...doc.data()}),
              )
              .toList(),
        );
  }

  // Table methods
  Future<String> createTable(TableModel table) async {
    try {
      await _firestore.collection('tables').doc(table.id).set(table.toMap());
      return table.id;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการสร้างโต๊ะ: $e');
    }
  }

  Future<TableModel?> getTableByQrCode(String qrCodeData) async {
    try {
      final normalized = _normalizeQrCodeData(qrCodeData);
      if (normalized.isEmpty) return null;

      final querySnapshot = await _firestore
          .collection('tables')
          .where('qrCodeData', isEqualTo: normalized)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final doc = querySnapshot.docs.first;
        return TableModel.fromMap({'id': doc.id, ...doc.data()});
      }
      return null;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลโต๊ะ: $e');
    }
  }

  Future<TableModel?> getTableById(String tableId) async {
    try {
      final docRef = _firestore.collection('tables').doc(tableId);
      final doc = await docRef.get();
      if (doc.exists) {
        return TableModel.fromMap({'id': doc.id, ...doc.data()!});
      }

      final querySnapshot = await _firestore
          .collection('tables')
          .where('id', isEqualTo: tableId)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final fallbackDoc = querySnapshot.docs.first;
        return TableModel.fromMap({
          'id': fallbackDoc.id,
          ...fallbackDoc.data(),
        });
      }
      return null;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลโต๊ะ: $e');
    }
  }

  Stream<List<TableModel>> getTablesByRestaurant(String restaurantId) {
    return _firestore
        .collection('tables')
        .where('restaurantId', isEqualTo: restaurantId)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => TableModel.fromMap({'id': doc.id, ...doc.data()}))
              .toList(),
        );
  }

  Future<void> updateTableMenuIds(String tableId, List<String> menuIds) async {
    try {
      final docRef = _firestore.collection('tables').doc(tableId);
      final doc = await docRef.get();
      if (doc.exists) {
        await docRef.update({'menuIds': menuIds});
        return;
      }

      final querySnapshot = await _firestore
          .collection('tables')
          .where('id', isEqualTo: tableId)
          .limit(1)
          .get();

      if (querySnapshot.docs.isEmpty) {
        throw Exception('ไม่พบโต๊ะที่ต้องการอัปเดตเมนู');
      }

      await querySnapshot.docs.first.reference.update({'menuIds': menuIds});
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปเดตเมนู: $e');
    }
  }

  Future<void> updateTable(TableModel table) async {
    try {
      final docRef = _firestore.collection('tables').doc(table.id);
      final doc = await docRef.get();
      if (doc.exists) {
        await docRef.update(table.toMap());
        return;
      }

      final querySnapshot = await _firestore
          .collection('tables')
          .where('id', isEqualTo: table.id)
          .limit(1)
          .get();

      if (querySnapshot.docs.isEmpty) {
        throw Exception('ไม่พบโต๊ะที่ต้องการอัปเดต');
      }

      await querySnapshot.docs.first.reference.update(table.toMap());
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปเดตโต๊ะ: $e');
    }
  }

  Future<TableModel?> resolveTableFromQrPayload(String rawValue) async {
    try {
      var input = rawValue.trim();
      if (input.isEmpty) return null;

      String? qrDataCandidate;
      String? tableIdCandidate;

      final uri = Uri.tryParse(input);
      final isHttpScheme =
          uri != null &&
          uri.hasScheme &&
          (uri.scheme == 'http' || uri.scheme == 'https');

      if (isHttpScheme) {
        final codeParam = uri.queryParameters['code'];
        if (codeParam != null && codeParam.isNotEmpty) {
          qrDataCandidate = Uri.decodeComponent(codeParam);
        }
        final tableParam = uri.queryParameters['tableId'];
        if (tableParam != null && tableParam.isNotEmpty) {
          tableIdCandidate = tableParam;
        }
      }

      qrDataCandidate ??= _normalizeQrCodeData(input);

      if (qrDataCandidate.isNotEmpty) {
        final table = await getTableByQrCode(qrDataCandidate);
        if (table != null) {
          return table;
        }
      }

      tableIdCandidate ??= _extractTableId(qrDataCandidate);

      if (tableIdCandidate != null && tableIdCandidate.isNotEmpty) {
        return await getTableById(tableIdCandidate);
      }

      return null;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการตรวจสอบ QR Code โต๊ะ: $e');
    }
  }

  String _normalizeQrCodeData(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return trimmed;
    try {
      return Uri.decodeComponent(trimmed);
    } catch (_) {
      return trimmed;
    }
  }

  String? _extractTableId(String? qrCodeData) {
    if (qrCodeData == null || qrCodeData.isEmpty) return null;
    final pattern = RegExp(r'table_[^_]+_(.+)$');
    final match = pattern.firstMatch(qrCodeData);
    return match?.group(1);
  }

  // Menu methods
  Future<String> createMenu(MenuModel menu) async {
    try {
      // Remove 'id' field from map since Firestore will create document ID
      final menuMap = menu.toMap();
      menuMap.remove('id'); // Remove the UUID, let Firestore create document ID

      final docRef = await _firestore.collection('menus').add(menuMap);
      return docRef.id;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการสร้างเมนู: $e');
    }
  }

  Future<List<MenuModel>> getMenusByRestaurant(String restaurantId) async {
    try {
      return await retryWithBackoff<List<MenuModel>>(
        operation: () => withTimeout<List<MenuModel>>(
          () async {
            // ใช้ cache ก่อน
            final querySnapshot = await _firestore
                .collection('menus')
                .where('restaurantId', isEqualTo: restaurantId)
                .get(const GetOptions(source: Source.serverAndCache));

            return querySnapshot.docs
                .map((doc) => MenuModel.fromMap({'id': doc.id, ...doc.data()}))
                .toList();
          },
          timeout: const Duration(seconds: 15),
          timeoutMessage: 'การโหลดเมนูใช้เวลานานเกินไป',
        ),
        maxRetries: 3,
        initialDelay: const Duration(milliseconds: 500),
        shouldRetry: (error) {
          final errorStr = error.toString().toLowerCase();
          return errorStr.contains('network') ||
              errorStr.contains('timeout') ||
              errorStr.contains('unavailable') ||
              errorStr.contains('deadline');
        },
      );
    } catch (e) {
      debugPrint('Error loading menus, trying cache only: $e');
      // พยายามใช้ cache เท่านั้น
      try {
        final querySnapshot = await _firestore
            .collection('menus')
            .where('restaurantId', isEqualTo: restaurantId)
            .get(const GetOptions(source: Source.cache));
        debugPrint('✅ Loaded menus from cache');
        return querySnapshot.docs
            .map((doc) => MenuModel.fromMap({'id': doc.id, ...doc.data()}))
            .toList();
      } catch (cacheError) {
        debugPrint('Cache read error: $cacheError');
        throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลเมนู: $e');
      }
    }
  }

  Stream<List<MenuModel>> getMenusByRestaurantStream(String restaurantId) {
    // ใช้ resilient stream ที่จัดการ connection issues อัตโนมัติ
    final resilientStream = ResilientStream<QuerySnapshot>(
      () => _firestore
          .collection('menus')
          .where('restaurantId', isEqualTo: restaurantId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
    );

    return resilientStream.stream
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            final data = doc.data();
            if (data == null) {
              return MenuModel.fromMap({'id': doc.id});
            }
            // สร้าง map ใหม่โดยรวม id และ data
            final dataMap = <String, dynamic>{'id': doc.id};
            if (data is Map) {
              dataMap.addAll(Map<String, dynamic>.from(data));
            }
            return MenuModel.fromMap(dataMap);
          }).toList();
        })
        .handleError((error) {
          debugPrint('Error in menu stream mapping: $error');
          return <MenuModel>[];
        });
  }

  Future<MenuModel?> getMenu(String menuId) async {
    try {
      // ลองค้นหาด้วย document ID ก่อน
      final doc = await _firestore.collection('menus').doc(menuId).get();
      if (doc.exists) {
        return MenuModel.fromMap({'id': doc.id, ...doc.data()!});
      }

      // ถ้าไม่พบด้วย document ID ลองค้นหาด้วย field 'id'
      debugPrint(
        'Menu not found by document ID: $menuId, trying to find by field "id"...',
      );
      final querySnapshot = await _firestore
          .collection('menus')
          .where('id', isEqualTo: menuId)
          .limit(1)
          .get();

      if (querySnapshot.docs.isNotEmpty) {
        final foundDoc = querySnapshot.docs.first;
        debugPrint('Menu found by field "id", document ID: ${foundDoc.id}');
        return MenuModel.fromMap({'id': foundDoc.id, ...foundDoc.data()});
      }

      debugPrint('Menu not found by document ID or field "id": $menuId');
      return null;
    } catch (e) {
      debugPrint('Error in getMenu: $e');
      throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลเมนู: $e');
    }
  }

  Future<List<MenuModel>> getMenusByIds(List<String> menuIds) async {
    try {
      if (menuIds.isEmpty) return [];

      final querySnapshot = await _firestore
          .collection('menus')
          .where(FieldPath.documentId, whereIn: menuIds)
          .get();

      return querySnapshot.docs
          .map((doc) => MenuModel.fromMap({'id': doc.id, ...doc.data()}))
          .toList();
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลเมนู: $e');
    }
  }

  Future<void> updateMenu(MenuModel menu) async {
    try {
      debugPrint('Updating menu with ID: ${menu.id}');

      // Remove 'id' field from map before updating (same as createMenu)
      final menuMap = menu.toMap();
      menuMap.remove('id');

      // Try to update by document ID first
      final docRef = _firestore.collection('menus').doc(menu.id);

      try {
        await docRef.update(menuMap);
        debugPrint('Menu updated successfully by document ID');
        return;
      } catch (e) {
        // If update fails (document not found), try to find by field 'id'
        debugPrint(
          'Update by document ID failed: $e, trying to find by field "id"...',
        );

        final querySnapshot = await _firestore
            .collection('menus')
            .where('id', isEqualTo: menu.id)
            .limit(1)
            .get();

        if (querySnapshot.docs.isEmpty) {
          debugPrint('Menu not found by field "id" either');
          throw Exception('ไม่พบเมนูที่ต้องการอัปเดต (ID: ${menu.id})');
        }

        // Found by 'id' field, update using document ID
        final foundDoc = querySnapshot.docs.first;
        debugPrint('Found menu by field "id", document ID: ${foundDoc.id}');
        await foundDoc.reference.update(menuMap);
        debugPrint('Menu updated successfully by field "id"');
      }
    } catch (e) {
      debugPrint('Error in updateMenu: $e');
      throw Exception('เกิดข้อผิดพลาดในการอัปเดตเมนู: $e');
    }
  }

  Future<void> deleteMenu(String menuId) async {
    try {
      debugPrint('Attempting to delete menu with ID: $menuId');

      // First, try to delete by document ID (for new menus)
      final docRef = _firestore.collection('menus').doc(menuId);
      final docSnapshot = await docRef.get();

      if (docSnapshot.exists) {
        debugPrint('Found menu by document ID, deleting...');
        await docRef.delete();
        debugPrint('Menu deleted successfully by document ID');
        return;
      }

      debugPrint('Menu not found by document ID, searching by field "id"...');
      // If not found by document ID, try to find by 'id' field (for old menus with UUID)
      final querySnapshot = await _firestore
          .collection('menus')
          .where('id', isEqualTo: menuId)
          .limit(1)
          .get();

      if (querySnapshot.docs.isEmpty) {
        debugPrint('Menu not found by field "id" either');
        throw Exception('ไม่พบเมนูที่ต้องการลบ (ID: $menuId)');
      }

      // Found by 'id' field, delete using document ID
      final foundDoc = querySnapshot.docs.first;
      debugPrint('Found menu by field "id", document ID: ${foundDoc.id}');
      await foundDoc.reference.delete();
      debugPrint('Menu deleted successfully by field "id"');
    } catch (e) {
      debugPrint('Error in deleteMenu: $e');
      throw Exception('เกิดข้อผิดพลาดในการลบเมนู: $e');
    }
  }

  // Post methods
  Future<String> createPost(PostModel post) async {
    try {
      // ใช้ .set() เพื่อใช้ id ที่กำหนดเอง
      await _firestore.collection('posts').doc(post.id).set(post.toMap());
      return post.id;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการสร้างโพสต์: $e');
    }
  }

  Future<PostModel?> getPostById(String postId) async {
    try {
      final doc = await _firestore.collection('posts').doc(postId).get();
      if (doc.exists) {
        final data = doc.data();
        return PostModel.fromMap({'id': doc.id, ...(data ?? {})});
      }
      return null;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลโพสต์: $e');
    }
  }

  Stream<PostModel?> getPostStream(String postId) {
    return _firestore.collection('posts').doc(postId).snapshots().map((doc) {
      if (doc.exists) {
        final data = doc.data();
        return PostModel.fromMap({'id': doc.id, ...(data ?? {})});
      }
      return null;
    });
  }

  Stream<List<PostModel>> getPosts({String? restaurantId, String? province}) {
    Query query = _firestore
        .collection('posts')
        .orderBy('createdAt', descending: true);

    if (restaurantId != null) {
      query = query.where('restaurantId', isEqualTo: restaurantId);
    }

    if (province != null) {
      query = query.where('province', isEqualTo: province);
    }

    return query.snapshots().map(
      (snapshot) => snapshot.docs.map((doc) {
        final data = doc.data() as Map<String, dynamic>?;
        return PostModel.fromMap({'id': doc.id, ...(data ?? {})});
      }).toList(),
    );
  }

  Future<void> likePost(String postId, String userId) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);
      final postDoc = await postRef.get();
      if (!postDoc.exists) return;

      final postData = postDoc.data()!;
      final postOwnerId = postData['userId'] as String;

      // Update likes
      await postRef.update({
        'likes': FieldValue.arrayUnion([userId]),
      });

      // Create notification if not liking own post
      if (postOwnerId != userId) {
        final actor = await getUserById(userId);
        final notificationId = DateTime.now().millisecondsSinceEpoch.toString();
        final notification = FeedNotificationModel(
          id: notificationId,
          userId: postOwnerId,
          postId: postId,
          actorId: userId,
          actorName: actor?.displayName,
          actorImageUrl: actor?.photoUrl,
          type: FeedNotificationType.like,
          createdAt: DateTime.now(),
        );
        await _firestore
            .collection('feed_notifications')
            .doc(notificationId)
            .set(notification.toMap());

        // Send push notification
        try {
          final notificationService = NotificationService();
          await notificationService.notifyFeedActivity(
            title: 'มีคนกดไลค์โพสต์ของคุณ',
            body: '${actor?.displayName ?? "ใครบางคน"} กดไลค์โพสต์ของคุณ',
          );
        } catch (e) {
          // Ignore notification errors
        }
      }
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการกดไลค์: $e');
    }
  }

  Future<void> unlikePost(String postId, String userId) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);
      await postRef.update({
        'likes': FieldValue.arrayRemove([userId]),
      });
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการยกเลิกไลค์: $e');
    }
  }

  Future<void> addComment(String postId, CommentModel comment) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);
      final postDoc = await postRef.get();
      if (!postDoc.exists) return;

      final postData = postDoc.data()!;
      final postOwnerId = postData['userId'] as String;

      // Update comments
      await postRef.update({
        'comments': FieldValue.arrayUnion([comment.toMap()]),
      });

      // Create notification if not commenting on own post
      if (postOwnerId != comment.userId) {
        final actor = await getUserById(comment.userId);
        final notificationId = DateTime.now().millisecondsSinceEpoch.toString();
        final notification = FeedNotificationModel(
          id: notificationId,
          userId: postOwnerId,
          postId: postId,
          actorId: comment.userId,
          actorName: actor?.displayName,
          actorImageUrl: actor?.photoUrl,
          type: FeedNotificationType.comment,
          commentId: comment.id,
          commentContent: comment.content,
          createdAt: DateTime.now(),
        );
        await _firestore
            .collection('feed_notifications')
            .doc(notificationId)
            .set(notification.toMap());

        // Send push notification
        try {
          final notificationService = NotificationService();
          await notificationService.notifyFeedActivity(
            title: 'มีคนคอมเมนท์โพสต์ของคุณ',
            body:
                '${actor?.displayName ?? "ใครบางคน"} คอมเมนท์: ${comment.content.length > 50 ? "${comment.content.substring(0, 50)}..." : comment.content}',
          );
        } catch (e) {
          // Ignore notification errors
        }
      }
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการเพิ่มคอมเมนท์: $e');
    }
  }

  Future<void> sharePost(String postId, String userId) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);
      final postDoc = await postRef.get();
      if (!postDoc.exists) return;

      final postData = postDoc.data()!;
      final postOwnerId = postData['userId'] as String;

      // Update shares
      await postRef.update({
        'shares': FieldValue.arrayUnion([userId]),
      });

      // Create notification if not sharing own post
      if (postOwnerId != userId) {
        final actor = await getUserById(userId);
        final notificationId = DateTime.now().millisecondsSinceEpoch.toString();
        final notification = FeedNotificationModel(
          id: notificationId,
          userId: postOwnerId,
          postId: postId,
          actorId: userId,
          actorName: actor?.displayName,
          actorImageUrl: actor?.photoUrl,
          type: FeedNotificationType.share,
          createdAt: DateTime.now(),
        );
        await _firestore
            .collection('feed_notifications')
            .doc(notificationId)
            .set(notification.toMap());

        // Send push notification
        try {
          final notificationService = NotificationService();
          await notificationService.notifyFeedActivity(
            title: 'มีคนแชร์โพสต์ของคุณ',
            body: '${actor?.displayName ?? "ใครบางคน"} แชร์โพสต์ของคุณ',
          );
        } catch (e) {
          // Ignore notification errors
        }
      }
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการแชร์: $e');
    }
  }

  Future<void> unsharePost(String postId, String userId) async {
    try {
      final postRef = _firestore.collection('posts').doc(postId);
      await postRef.update({
        'shares': FieldValue.arrayRemove([userId]),
      });

      // ลบ shared post
      final sharedPostsQuery = await _firestore
          .collection('shared_posts')
          .where('userId', isEqualTo: userId)
          .where('originalPostId', isEqualTo: postId)
          .get();

      for (var doc in sharedPostsQuery.docs) {
        await doc.reference.delete();
      }
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการยกเลิกแชร์: $e');
    }
  }

  // Shared Posts methods
  Future<String> createSharedPost(SharedPostModel sharedPost) async {
    try {
      await _firestore
          .collection('shared_posts')
          .doc(sharedPost.id)
          .set(sharedPost.toMap());
      return sharedPost.id;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการสร้างโพสต์ที่แชร์: $e');
    }
  }

  Stream<List<SharedPostModel>> getSharedPostsByUser(String userId) {
    return _firestore
        .collection('shared_posts')
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final sharedPosts = snapshot.docs.map((doc) {
            final data = doc.data() as Map<String, dynamic>?;
            return SharedPostModel.fromMap({'id': doc.id, ...(data ?? {})});
          }).toList();

          // Sort by sharedAt descending (newest first)
          sharedPosts.sort((a, b) => b.sharedAt.compareTo(a.sharedAt));
          return sharedPosts;
        });
  }

  Future<void> deleteSharedPost(String sharedPostId) async {
    try {
      await _firestore.collection('shared_posts').doc(sharedPostId).delete();
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการลบโพสต์ที่แชร์: $e');
    }
  }

  // User methods
  Future<UserModel?> getUserById(String userId) async {
    try {
      final doc = await _firestore.collection('users').doc(userId).get();
      if (doc.exists) {
        return UserModel.fromMap(doc.data()!);
      }
      return null;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลผู้ใช้: $e');
    }
  }

  Stream<UserModel?> getUserStream(String userId) {
    return _firestore.collection('users').doc(userId).snapshots().map((doc) {
      if (doc.exists) {
        return UserModel.fromMap(doc.data()!);
      }
      return null;
    });
  }

  // Storage methods
  Future<String> uploadPostImage(
    File imageFile,
    String postId,
    int index,
  ) async {
    try {
      // Optimize image before upload
      final optimizedFile = await ImageOptimizer.optimizeForPost(imageFile);

      final fileName = 'image_$index.jpg';
      final ref = _storage.ref().child('posts/$postId/$fileName');

      // Upload optimized file and wait for completion
      final uploadTask = ref.putFile(optimizedFile);
      final snapshot = await uploadTask;

      // Get download URL after upload completes successfully
      final downloadUrl = await snapshot.ref.getDownloadURL();

      // Clean up temporary optimized file if it's different from original
      if (optimizedFile.path != imageFile.path) {
        try {
          await optimizedFile.delete();
        } catch (e) {
          // Ignore cleanup errors
        }
      }

      return downloadUrl;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปโหลดรูปภาพ: $e');
    }
  }

  Future<List<String>> uploadPostImages(
    List<File> imageFiles,
    String postId,
  ) async {
    try {
      final List<String> imageUrls = [];

      for (int i = 0; i < imageFiles.length; i++) {
        final url = await uploadPostImage(imageFiles[i], postId, i);
        imageUrls.add(url);
      }

      return imageUrls;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปโหลดรูปภาพ: $e');
    }
  }

  Future<String> uploadMenuImage(File imageFile, String menuId) async {
    try {
      // Optimize image before upload
      final optimizedFile = await ImageOptimizer.optimizeForMenu(imageFile);

      final fileName = 'menu_$menuId.jpg';
      final ref = _storage.ref().child('menus/$menuId/$fileName');

      // Upload optimized file and wait for completion
      final uploadTask = ref.putFile(optimizedFile);
      final snapshot = await uploadTask;

      // Get download URL after upload completes successfully
      final downloadUrl = await snapshot.ref.getDownloadURL();

      // Clean up temporary optimized file if it's different from original
      if (optimizedFile.path != imageFile.path) {
        try {
          await optimizedFile.delete();
        } catch (e) {
          // Ignore cleanup errors
        }
      }

      return downloadUrl;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปโหลดรูปภาพเมนู: $e');
    }
  }

  Future<String> uploadRestaurantImage(
    File imageFile,
    String restaurantId,
  ) async {
    try {
      // Optimize image before upload
      final optimizedFile = await ImageOptimizer.optimizeForRestaurant(
        imageFile,
      );

      final fileName = 'restaurant_$restaurantId.jpg';
      final ref = _storage.ref().child('restaurants/$restaurantId/$fileName');

      // Upload optimized file and wait for completion
      final uploadTask = ref.putFile(optimizedFile);
      final snapshot = await uploadTask;

      // Get download URL after upload completes successfully
      final downloadUrl = await snapshot.ref.getDownloadURL();

      // Clean up temporary optimized file if it's different from original
      if (optimizedFile.path != imageFile.path) {
        try {
          await optimizedFile.delete();
        } catch (e) {
          // Ignore cleanup errors
        }
      }

      return downloadUrl;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปโหลดรูปภาพร้าน: $e');
    }
  }

  // Order methods
  Future<String> createOrder(OrderModel order) async {
    try {
      await _firestore.collection('orders').doc(order.id).set(order.toMap());

      // Emit event for order created (for printer and other listeners)
      // ไม่เรียก printer โดยตรง - ให้ listener จัดการแทน
      OrderEventService().emitOrderCreated(order);

      return order.id;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการสร้างออเดอร์: $e');
    }
  }

  Future<OrderModel?> getOrder(String orderId) async {
    try {
      final doc = await _firestore.collection('orders').doc(orderId).get();
      if (doc.exists) {
        return OrderModel.fromMap({'id': doc.id, ...doc.data()!});
      }
      return null;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลออเดอร์: $e');
    }
  }

  Stream<List<OrderModel>> getOrdersByRestaurant(String restaurantId) {
    // ใช้ ResilientStream เพื่อ auto-reconnect เมื่อ network ไม่เสถียร
    final resilientStream = ResilientStream<QuerySnapshot>(
      () => _firestore
          .collection('orders')
          .where('restaurantId', isEqualTo: restaurantId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
    );

    return resilientStream.stream
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            final data = doc.data();
            if (data == null) {
              return OrderModel.fromMap({'id': doc.id});
            }
            // สร้าง map ใหม่โดยรวม id และ data
            final dataMap = <String, dynamic>{'id': doc.id};
            if (data is Map) {
              dataMap.addAll(Map<String, dynamic>.from(data));
            }
            return OrderModel.fromMap(dataMap);
          }).toList(),
        )
        .handleError((error) {
          debugPrint('Error in orders stream mapping: $error');
          return <OrderModel>[];
        });
  }

  Stream<List<OrderModel>> getOrdersByTable(String tableId) {
    // ใช้ ResilientStream เพื่อ auto-reconnect เมื่อ network ไม่เสถียร
    final resilientStream = ResilientStream<QuerySnapshot>(
      () => _firestore
          .collection('orders')
          .where('tableId', isEqualTo: tableId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
    );

    return resilientStream.stream
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            final data = doc.data();
            if (data == null) {
              return OrderModel.fromMap({'id': doc.id});
            }
            // สร้าง map ใหม่โดยรวม id และ data
            final dataMap = <String, dynamic>{'id': doc.id};
            if (data is Map) {
              dataMap.addAll(Map<String, dynamic>.from(data));
            }
            return OrderModel.fromMap(dataMap);
          }).toList(),
        )
        .handleError((error) {
          debugPrint('Error in table orders stream mapping: $error');
          return <OrderModel>[];
        });
  }

  Stream<List<OrderModel>> getPendingOrdersByRestaurant(String restaurantId) {
    // ใช้ ResilientStream เพื่อ auto-reconnect เมื่อ network ไม่เสถียร
    // สำคัญมาก! เพราะ stream นี้ใช้สำหรับ notification ออเดอร์ใหม่
    final resilientStream = ResilientStream<QuerySnapshot>(
      () => _firestore
          .collection('orders')
          .where('restaurantId', isEqualTo: restaurantId)
          .where('status', isEqualTo: 'pending')
          .orderBy('createdAt', descending: false)
          .snapshots(),
    );

    return resilientStream.stream
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            final data = doc.data();
            if (data == null) {
              return OrderModel.fromMap({'id': doc.id});
            }
            // สร้าง map ใหม่โดยรวม id และ data
            final dataMap = <String, dynamic>{'id': doc.id};
            if (data is Map) {
              dataMap.addAll(Map<String, dynamic>.from(data));
            }
            return OrderModel.fromMap(dataMap);
          }).toList(),
        )
        .handleError((error) {
          debugPrint('Error in pending orders stream mapping: $error');
          return <OrderModel>[];
        });
  }

  Future<void> updateOrderStatus(String orderId, OrderStatus status) async {
    try {
      // อ่าน order ปัจจุบันเพื่อหา oldStatus
      final orderDoc = await _firestore.collection('orders').doc(orderId).get();
      if (!orderDoc.exists) {
        throw Exception('Order not found: $orderId');
      }
      final currentData = orderDoc.data()!;
      final oldStatusStr = currentData['status'] as String;
      final oldStatus = OrderStatus.values.firstWhere(
        (s) => s.toString().split('.').last == oldStatusStr,
        orElse: () => OrderStatus.pending,
      );

      final updateData = <String, dynamic>{
        'status': status.toString().split('.').last,
      };

      if (status == OrderStatus.confirmed) {
        updateData['confirmedAt'] = DateTime.now().toIso8601String();
      } else if (status == OrderStatus.completed) {
        updateData['completedAt'] = DateTime.now().toIso8601String();
      } else if (status == OrderStatus.paid) {
        updateData['paidAt'] = DateTime.now().toIso8601String();
      }

      await _firestore.collection('orders').doc(orderId).update(updateData);

      // Emit OrderStatusChangedEvent (สำหรับ NotificationListener)
      // อ่าน order ใหม่เพื่อส่งไปใน event
      final updatedOrderDoc = await _firestore
          .collection('orders')
          .doc(orderId)
          .get();
      if (updatedOrderDoc.exists) {
        final updatedData = updatedOrderDoc.data()!;
        final updatedOrder = OrderModel.fromMap({
          'id': orderId,
          ...updatedData,
        });
        OrderEventService().emitOrderStatusChanged(
          orderId: orderId,
          oldStatus: oldStatus,
          newStatus: status,
          order: updatedOrder,
        );

        // Emit OrderPaidEvent (สำหรับ StockDeductionListener)
        // หัก stock เฉพาะเมื่อ order ถูกจ่ายเงิน (paid)
        if (status == OrderStatus.paid) {
          OrderEventService().emitOrderPaid(updatedOrder);
          debugPrint(
            '📢 [OrderEvent] Emitted OrderPaidEvent for order: $orderId (StockDeductionListener will handle stock deduction)',
          );
        }
      }

      // ไม่หัก stock จาก OrderCompletedEvent อีกต่อไป
      // Stock จะถูกหักเฉพาะเมื่อ order ถูกจ่ายเงิน (OrderPaidEvent)
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปเดตสถานะออเดอร์: $e');
    }
  }

  // อัปเดต flag stockDeducted ในออเดอร์
  Future<void> updateOrderStockDeducted(
    String orderId,
    bool stockDeducted,
  ) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'stockDeducted': stockDeducted,
      });
    } catch (e) {
      debugPrint('Error updating stockDeducted for order $orderId: $e');
      // ไม่ throw เพื่อไม่ให้กระทบการทำงานหลัก
    }
  }

  /// Mark order as printed using Firestore transaction (ป้องกันการพิมพ์ซ้ำจากหลายเครื่อง)
  /// Returns true if successfully marked (เครื่องนี้จะพิมพ์), false if already printed (เครื่องอื่นพิมพ์ไปแล้ว)
  ///
  /// วิธีทำงาน:
  /// 1. ใช้ Firestore transaction เพื่ออ่านและอัปเดต printedAt
  /// 2. ถ้า printedAt ยังไม่มี → set และ return true (เครื่องนี้จะพิมพ์)
  /// 3. ถ้า printedAt มีแล้ว → return false (เครื่องอื่นพิมพ์ไปแล้ว)
  /// 4. Firestore transaction จะ retry อัตโนมัติถ้ามี conflict
  Future<bool> markOrderAsPrinted(String orderId) async {
    try {
      final orderRef = _firestore.collection('orders').doc(orderId);

      debugPrint(
        '🔒 [Print] เริ่ม transaction เพื่อ mark order $orderId as printed',
      );

      // ใช้ transaction เพื่อให้แค่เครื่องเดียวที่สามารถ set printedAt ได้
      // Firestore transaction จะ retry อัตโนมัติถ้ามี conflict (หลายเครื่องพยายาม set พร้อมกัน)
      final result = await _firestore.runTransaction<bool>((transaction) async {
        // อ่าน order document
        final orderDoc = await transaction.get(orderRef);

        if (!orderDoc.exists) {
          debugPrint('⚠️ [Print] ออเดอร์ $orderId ไม่พบในฐานข้อมูล');
          return false;
        }

        final data = orderDoc.data()!;

        // ตรวจสอบว่าพิมพ์ไปแล้วหรือยัง (อ่านจาก Firestore โดยตรง - ไม่ใช้ order จาก stream)
        if (data['printedAt'] != null) {
          final printedAt = data['printedAt'] as String;
          debugPrint(
            '⚠️ [Print] ออเดอร์ $orderId พิมพ์ไปแล้วเมื่อ $printedAt - ข้ามการพิมพ์ซ้ำ (เครื่องอื่นพิมพ์ไปแล้ว)',
          );
          return false; // เครื่องอื่นพิมพ์ไปแล้ว
        }

        // ตั้งค่า printedAt (เครื่องนี้จะพิมพ์)
        // Transaction จะ commit ถ้าไม่มี conflict
        final now = DateTime.now().toIso8601String();
        transaction.update(orderRef, {'printedAt': now});

        debugPrint(
          '✅ [Print] ตั้งค่า printedAt สำหรับออเดอร์ $orderId ที่ $now - เครื่องนี้จะพิมพ์',
        );
        return true; // เครื่องนี้จะพิมพ์
      });

      if (result) {
        debugPrint(
          '✅ [Print] Transaction สำเร็จ - เครื่องนี้ได้รับสิทธิ์พิมพ์ออเดอร์ $orderId',
        );
      } else {
        debugPrint(
          '⚠️ [Print] Transaction return false - ออเดอร์ $orderId ถูกพิมพ์ไปแล้วโดยเครื่องอื่น',
        );
      }

      return result;
    } catch (e, stackTrace) {
      debugPrint('❌ [Print] เกิดข้อผิดพลาดในการ mark order as printed: $e');
      debugPrint('   Stack trace: $stackTrace');
      // ถ้ามี error ให้ข้ามการพิมพ์ (ป้องกันการพิมพ์ซ้ำ)
      return false;
    }
  }

  Future<void> requestPayment(String orderId) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'status': 'ready', // เปลี่ยนเป็น ready เพื่อแจ้งเตือนลูกค้า
      });
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการเรียกเก็บเงิน: $e');
    }
  }

  Stream<OrderModel?> getOrderStream(String orderId) {
    // ใช้ ResilientStream เพื่อ auto-reconnect เมื่อ network ไม่เสถียร
    final resilientStream = ResilientStream<DocumentSnapshot>(
      () => _firestore.collection('orders').doc(orderId).snapshots(),
    );

    return resilientStream.stream
        .map((doc) {
          if (doc.exists) {
            final data = doc.data();
            if (data == null) {
              return OrderModel.fromMap({'id': doc.id});
            }
            // สร้าง map ใหม่โดยรวม id และ data
            final dataMap = <String, dynamic>{'id': doc.id};
            if (data is Map) {
              dataMap.addAll(Map<String, dynamic>.from(data));
            }
            return OrderModel.fromMap(dataMap);
          }
          return null;
        })
        .handleError((error) {
          debugPrint('Error in order stream: $error');
          return null;
        });
  }

  Stream<List<OrderModel>> getOrdersByCustomer(String customerId) {
    // ใช้ ResilientStream เพื่อ auto-reconnect เมื่อ network ไม่เสถียร
    final resilientStream = ResilientStream<QuerySnapshot>(
      () => _firestore
          .collection('orders')
          .where('customerId', isEqualTo: customerId)
          .orderBy('createdAt', descending: true)
          .snapshots(),
    );

    return resilientStream.stream
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            final data = doc.data();
            if (data == null) {
              return OrderModel.fromMap({'id': doc.id});
            }
            // สร้าง map ใหม่โดยรวม id และ data
            final dataMap = <String, dynamic>{'id': doc.id};
            if (data is Map) {
              dataMap.addAll(Map<String, dynamic>.from(data));
            }
            return OrderModel.fromMap(dataMap);
          }).toList(),
        )
        .handleError((error) {
          debugPrint('Error in customer orders stream mapping: $error');
          return <OrderModel>[];
        });
  }

  Future<void> requestBill(String orderId) async {
    try {
      await _firestore.collection('orders').doc(orderId).update({
        'status': 'ready', // เปลี่ยนเป็น ready เพื่อแจ้งเตือนลูกค้า
      });
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการเรียกเก็บเงิน: $e');
    }
  }

  // ลบออเดอร์ที่ผ่านไปแล้ว 1 วันอัตโนมัติ
  // เรียกใช้เมื่อร้านเปิดแอปเพื่อประหยัดพื้นที่ใน Firebase
  Future<int> deleteOldOrders({
    required String restaurantId,
    int daysOld = 1,
  }) async {
    try {
      final cutoffDate = DateTime.now().subtract(Duration(days: daysOld));
      final cutoffTimestamp = cutoffDate.toIso8601String();

      // Query ออเดอร์ของร้านค้านี้ที่สร้างก่อน cutoffDate
      final query = await _firestore
          .collection('orders')
          .where('restaurantId', isEqualTo: restaurantId)
          .where('createdAt', isLessThan: cutoffTimestamp)
          .limit(1000) // เพิ่ม limit เพื่อให้ครอบคลุมมากขึ้น
          .get();

      if (query.docs.isEmpty) {
        debugPrint('ไม่มีออเดอร์เก่าที่ต้องลบ');
        return 0;
      }

      // Filter เฉพาะออเดอร์ที่ status เป็น completed หรือ paid
      final docsToDelete = query.docs.where((doc) {
        final data = doc.data();
        final status = data['status'] as String?;
        return status == 'completed' || status == 'paid';
      }).toList();

      if (docsToDelete.isEmpty) {
        debugPrint('ไม่มีออเดอร์เก่าที่ต้องลบ (ไม่มี status completed/paid)');
        return 0;
      }

      // ใช้ batch delete เพื่อประสิทธิภาพ (Firestore จำกัด 500 operations ต่อ batch)
      int totalDeleted = 0;
      final batches = <WriteBatch>[];
      WriteBatch? currentBatch = _firestore.batch();
      int batchCount = 0;

      for (final doc in docsToDelete) {
        currentBatch!.delete(doc.reference);
        batchCount++;
        totalDeleted++;

        // Firestore จำกัด 500 operations ต่อ batch
        if (batchCount >= 500) {
          batches.add(currentBatch);
          currentBatch = _firestore.batch();
          batchCount = 0;
        }
      }

      // เพิ่ม batch สุดท้ายถ้ามี
      if (batchCount > 0) {
        batches.add(currentBatch!);
      }

      // Execute ทุก batch
      for (final batch in batches) {
        await batch.commit();
      }

      debugPrint(
        'ลบออเดอร์เก่าแล้ว $totalDeleted ออเดอร์ (ผ่านไปแล้ว $daysOld วัน)',
      );
      return totalDeleted;
    } catch (e) {
      debugPrint('เกิดข้อผิดพลาดในการลบออเดอร์เก่า: $e');
      // ไม่ throw error เพื่อไม่ให้แอปเด้ง
      return 0;
    }
  }

  Future<void> confirmPayment(String orderId) async {
    try {
      await updateOrderStatus(orderId, OrderStatus.paid);
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการยืนยันการจ่ายเงิน: $e');
    }
  }

  // Feed Notification methods
  Stream<List<FeedNotificationModel>> getFeedNotifications(String userId) {
    return _firestore
        .collection('feed_notifications')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs.map((doc) {
            final data = doc.data();
            return FeedNotificationModel.fromMap({'id': doc.id, ...data});
          }).toList(),
        );
  }

  Stream<int> getUnreadFeedNotificationCount(String userId) {
    return _firestore
        .collection('feed_notifications')
        .where('userId', isEqualTo: userId)
        .where('isRead', isEqualTo: false)
        .snapshots()
        .map((snapshot) => snapshot.docs.length);
  }

  Future<void> markFeedNotificationAsRead(String notificationId) async {
    try {
      await _firestore
          .collection('feed_notifications')
          .doc(notificationId)
          .update({'isRead': true});
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปเดตการแจ้งเตือน: $e');
    }
  }

  Future<void> markAllFeedNotificationsAsRead(String userId) async {
    try {
      final querySnapshot = await _firestore
          .collection('feed_notifications')
          .where('userId', isEqualTo: userId)
          .where('isRead', isEqualTo: false)
          .get();

      final batch = _firestore.batch();
      for (var doc in querySnapshot.docs) {
        batch.update(doc.reference, {'isRead': true});
      }
      await batch.commit();
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปเดตการแจ้งเตือน: $e');
    }
  }

  // User methods
  Future<void> updateUser(
    String userId, {
    String? displayName,
    String? photoUrl,
  }) async {
    try {
      final updateData = <String, dynamic>{};
      if (displayName != null) {
        updateData['displayName'] = displayName;
      }
      if (photoUrl != null) {
        updateData['photoUrl'] = photoUrl;
      }
      if (updateData.isNotEmpty) {
        await _firestore.collection('users').doc(userId).update(updateData);
      }
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปเดตข้อมูลผู้ใช้: $e');
    }
  }

  // Stock methods
  Future<String> createStockItem(StockItem stockItem) async {
    try {
      final stockMap = stockItem.toMap();
      stockMap.remove(
        'id',
      ); // Remove the UUID, let Firestore create document ID

      final docRef = await _firestore.collection('stocks').add(stockMap);
      return docRef.id;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการสร้างสต๊อก: $e');
    }
  }

  Future<List<StockItem>> getStockItemsByRestaurant(String restaurantId) async {
    try {
      final querySnapshot = await _firestore
          .collection('stocks')
          .where('restaurantId', isEqualTo: restaurantId)
          .get();

      final stocks = querySnapshot.docs
          .map((doc) => StockItem.fromMap({'id': doc.id, ...doc.data()}))
          .toList();

      // Sort by name in Dart
      stocks.sort((a, b) => a.name.compareTo(b.name));
      return stocks;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลสต๊อก: $e');
    }
  }

  Stream<List<StockItem>> getStockItemsByRestaurantStream(String restaurantId) {
    return _firestore
        .collection('stocks')
        .where('restaurantId', isEqualTo: restaurantId)
        .snapshots()
        .map((snapshot) {
          final stocks = snapshot.docs
              .map((doc) => StockItem.fromMap({'id': doc.id, ...doc.data()}))
              .toList();
          // Sort by name in Dart
          stocks.sort((a, b) => a.name.compareTo(b.name));
          return stocks;
        });
  }

  Future<StockItem?> getStockItem(String stockId) async {
    try {
      final doc = await _firestore.collection('stocks').doc(stockId).get();
      if (doc.exists) {
        return StockItem.fromMap({'id': doc.id, ...doc.data()!});
      }
      return null;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการดึงข้อมูลสต๊อก: $e');
    }
  }

  Future<void> updateStockItem(StockItem stockItem) async {
    try {
      final stockMap = stockItem.toMap();
      stockMap.remove('id'); // Remove id from map
      stockMap['updatedAt'] = DateTime.now().toIso8601String();

      await _firestore.collection('stocks').doc(stockItem.id).update(stockMap);
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการอัปเดตสต๊อก: $e');
    }
  }

  Future<void> deleteStockItem(String stockId) async {
    try {
      await _firestore.collection('stocks').doc(stockId).delete();
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการลบสต๊อก: $e');
    }
  }

  // ดึงสต๊อกที่ใกล้หมด (low stock)
  Stream<List<StockItem>> getLowStockItems(String restaurantId) {
    return _firestore
        .collection('stocks')
        .where('restaurantId', isEqualTo: restaurantId)
        .snapshots()
        .map((snapshot) {
          final allItems = snapshot.docs
              .map((doc) => StockItem.fromMap({'id': doc.id, ...doc.data()}))
              .toList();

          // กรองเฉพาะที่ใกล้หมด
          final lowStockItems = allItems
              .where((item) => item.isLowStock)
              .toList();
          // Sort by name
          lowStockItems.sort((a, b) => a.name.compareTo(b.name));
          return lowStockItems;
        });
  }
}
