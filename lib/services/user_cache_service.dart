import 'dart:async';
import '../models/user_model.dart';
import 'database_service.dart';

/// Service สำหรับ cache user data เพื่อลด StreamBuilder subscriptions
/// ช่วยปรับปรุง performance ของ PostCard และ widgets อื่น ๆ
class UserCacheService {
  static final UserCacheService _instance = UserCacheService._internal();
  factory UserCacheService() => _instance;
  UserCacheService._internal();

  // In-memory cache สำหรับ user data
  final Map<String, UserModel> _userCache = {};
  final Map<String, DateTime> _cacheTimestamps = {};
  final Map<String, StreamSubscription<UserModel?>> _activeSubscriptions = {};

  // Cache TTL: 5 minutes
  static const Duration _cacheTTL = Duration(minutes: 5);

  /// Get user from cache or stream
  /// Returns cached user if available and fresh, otherwise subscribes to stream
  Stream<UserModel?> getUserStream(String userId) {
    // Check cache first
    final cachedUser = _userCache[userId];
    final cacheTimestamp = _cacheTimestamps[userId];

    if (cachedUser != null &&
        cacheTimestamp != null &&
        DateTime.now().difference(cacheTimestamp) < _cacheTTL) {
      // Return cached user immediately
      return Stream.value(cachedUser);
    }

    // Subscribe to stream and cache updates
    final controller = StreamController<UserModel?>();
    final subscription = DatabaseService().getUserStream(userId).listen(
          (user) {
            if (user != null) {
              _userCache[userId] = user;
              _cacheTimestamps[userId] = DateTime.now();
            }
            if (!controller.isClosed) {
              controller.add(user);
            }
          },
          onError: (error) {
            if (!controller.isClosed) {
              controller.addError(error);
            }
          },
          onDone: () {
            controller.close();
          },
        );

    _activeSubscriptions[userId] = subscription;
    controller.onCancel = () {
      subscription.cancel();
      _activeSubscriptions.remove(userId);
    };

    return controller.stream;
  }

  /// Get user from cache synchronously (returns null if not cached)
  UserModel? getCachedUser(String userId) {
    final cachedUser = _userCache[userId];
    final cacheTimestamp = _cacheTimestamps[userId];

    if (cachedUser != null &&
        cacheTimestamp != null &&
        DateTime.now().difference(cacheTimestamp) < _cacheTTL) {
      return cachedUser;
    }

    return null;
  }

  /// Update user in cache
  void updateUserCache(UserModel user) {
    _userCache[user.uid] = user;
    _cacheTimestamps[user.uid] = DateTime.now();
  }

  /// Clear cache for specific user
  void clearUserCache(String userId) {
    _userCache.remove(userId);
    _cacheTimestamps.remove(userId);
    _activeSubscriptions[userId]?.cancel();
    _activeSubscriptions.remove(userId);
  }

  /// Clear all cache
  void clearAllCache() {
    _userCache.clear();
    _cacheTimestamps.clear();
    for (var subscription in _activeSubscriptions.values) {
      subscription.cancel();
    }
    _activeSubscriptions.clear();
  }

  /// Cleanup old cache entries
  void cleanupOldCache() {
    final now = DateTime.now();
    final keysToRemove = <String>[];

    _cacheTimestamps.forEach((key, timestamp) {
      if (now.difference(timestamp) > _cacheTTL) {
        keysToRemove.add(key);
      }
    });

    for (var key in keysToRemove) {
      _userCache.remove(key);
      _cacheTimestamps.remove(key);
      _activeSubscriptions[key]?.cancel();
      _activeSubscriptions.remove(key);
    }
  }
}

