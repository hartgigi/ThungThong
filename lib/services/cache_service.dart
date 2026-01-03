import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/user_model.dart';
import '../models/restaurant_model.dart';
import '../models/menu_model.dart';

/// Service สำหรับจัดการ cache ข้อมูลที่ใช้บ่อย
/// รองรับ offline access และ pre-fetching
class CacheService {
  static final CacheService _instance = CacheService._internal();
  factory CacheService() => _instance;
  CacheService._internal();

  static const String _userCacheKey = 'cached_user';
  static const String _restaurantCacheKey = 'cached_restaurant_';
  static const String _menusCacheKey = 'cached_menus_';
  static const String _cacheTimestampKey = 'cache_timestamp_';
  
  static const Duration _cacheExpiry = Duration(hours: 24);

  /// Cache user data
  Future<void> cacheUser(UserModel user) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_userCacheKey, jsonEncode(user.toMap()));
      await prefs.setString(
        '${_cacheTimestampKey}user',
        DateTime.now().toIso8601String(),
      );
      debugPrint('✅ [Cache] Cached user data');
    } catch (e) {
      debugPrint('❌ [Cache] Error caching user: $e');
    }
  }

  /// Get cached user data
  Future<UserModel?> getCachedUser() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final userJson = prefs.getString(_userCacheKey);
      final timestampStr = prefs.getString('${_cacheTimestampKey}user');
      
      if (userJson == null) return null;
      
      // ตรวจสอบว่า cache หมดอายุหรือยัง
      if (timestampStr != null) {
        final timestamp = DateTime.parse(timestampStr);
        if (DateTime.now().difference(timestamp) > _cacheExpiry) {
          debugPrint('⚠️ [Cache] User cache expired');
          return null;
        }
      }
      
      final userMap = jsonDecode(userJson) as Map<String, dynamic>;
      return UserModel.fromMap(userMap);
    } catch (e) {
      debugPrint('❌ [Cache] Error getting cached user: $e');
      return null;
    }
  }

  /// Cache restaurant data
  Future<void> cacheRestaurant(RestaurantModel restaurant) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        '$_restaurantCacheKey${restaurant.id}',
        jsonEncode(restaurant.toMap()),
      );
      await prefs.setString(
        '${_cacheTimestampKey}restaurant_${restaurant.id}',
        DateTime.now().toIso8601String(),
      );
      debugPrint('✅ [Cache] Cached restaurant data: ${restaurant.id}');
    } catch (e) {
      debugPrint('❌ [Cache] Error caching restaurant: $e');
    }
  }

  /// Get cached restaurant data
  Future<RestaurantModel?> getCachedRestaurant(String restaurantId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final restaurantJson = prefs.getString('$_restaurantCacheKey$restaurantId');
      final timestampStr = prefs.getString('${_cacheTimestampKey}restaurant_$restaurantId');
      
      if (restaurantJson == null) return null;
      
      // ตรวจสอบว่า cache หมดอายุหรือยัง
      if (timestampStr != null) {
        final timestamp = DateTime.parse(timestampStr);
        if (DateTime.now().difference(timestamp) > _cacheExpiry) {
          debugPrint('⚠️ [Cache] Restaurant cache expired');
          return null;
        }
      }
      
      final restaurantMap = jsonDecode(restaurantJson) as Map<String, dynamic>;
      return RestaurantModel.fromMap(restaurantMap);
    } catch (e) {
      debugPrint('❌ [Cache] Error getting cached restaurant: $e');
      return null;
    }
  }

  /// Cache menus for a restaurant
  Future<void> cacheMenus(String restaurantId, List<MenuModel> menus) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final menusJson = jsonEncode(menus.map((m) => m.toMap()).toList());
      await prefs.setString('$_menusCacheKey$restaurantId', menusJson);
      await prefs.setString(
        '${_cacheTimestampKey}menus_$restaurantId',
        DateTime.now().toIso8601String(),
      );
      debugPrint('✅ [Cache] Cached ${menus.length} menus for restaurant $restaurantId');
    } catch (e) {
      debugPrint('❌ [Cache] Error caching menus: $e');
    }
  }

  /// Get cached menus
  Future<List<MenuModel>> getCachedMenus(String restaurantId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final menusJson = prefs.getString('$_menusCacheKey$restaurantId');
      final timestampStr = prefs.getString('${_cacheTimestampKey}menus_$restaurantId');
      
      if (menusJson == null) return [];
      
      // ตรวจสอบว่า cache หมดอายุหรือยัง
      if (timestampStr != null) {
        final timestamp = DateTime.parse(timestampStr);
        if (DateTime.now().difference(timestamp) > _cacheExpiry) {
          debugPrint('⚠️ [Cache] Menus cache expired');
          return [];
        }
      }
      
      final menusList = jsonDecode(menusJson) as List;
      return menusList.map((m) => MenuModel.fromMap(m as Map<String, dynamic>)).toList();
    } catch (e) {
      debugPrint('❌ [Cache] Error getting cached menus: $e');
      return [];
    }
  }

  /// Clear all cache
  Future<void> clearCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final keys = prefs.getKeys();
      for (final key in keys) {
        if (key.startsWith(_userCacheKey) ||
            key.startsWith(_restaurantCacheKey) ||
            key.startsWith(_menusCacheKey) ||
            key.startsWith(_cacheTimestampKey)) {
          await prefs.remove(key);
        }
      }
      debugPrint('✅ [Cache] Cleared all cache');
    } catch (e) {
      debugPrint('❌ [Cache] Error clearing cache: $e');
    }
  }

  /// Clear cache for specific restaurant
  Future<void> clearRestaurantCache(String restaurantId) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('$_restaurantCacheKey$restaurantId');
      await prefs.remove('${_cacheTimestampKey}restaurant_$restaurantId');
      await prefs.remove('$_menusCacheKey$restaurantId');
      await prefs.remove('${_cacheTimestampKey}menus_$restaurantId');
      debugPrint('✅ [Cache] Cleared cache for restaurant $restaurantId');
    } catch (e) {
      debugPrint('❌ [Cache] Error clearing restaurant cache: $e');
    }
  }
}

