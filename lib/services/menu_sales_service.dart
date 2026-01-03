import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'logger_service.dart';

/// Service สำหรับคำนวณยอดขายเมนูและจัดอันดับเมนูแนะนำ
/// รองรับ real-time updates และ cache เพื่อประสิทธิภาพ
class MenuSalesService {
  static final MenuSalesService _instance = MenuSalesService._internal();
  factory MenuSalesService() => _instance;
  MenuSalesService._internal();

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final LoggerService _logger = LoggerService();

  // Cache สำหรับยอดขายเมนู (key: restaurantId, value: Map<menuId, quantity>)
  final Map<String, Map<String, int>> _salesCache = {};
  
  // Cache สำหรับ stream results เพื่อลดการคำนวณซ้ำ
  final Map<String, List<MenuSaleRank>> _rankCache = {};
  
  // Debounce timers เพื่อลดการคำนวณบ่อยเกินไป
  final Map<String, Timer> _debounceTimers = {};
  
  // Cache timestamp เพื่อ invalidate cache เมื่อเกินเวลา
  final Map<String, DateTime> _cacheTimestamps = {};
  
  // Cache TTL: 5 minutes
  static const Duration _cacheTTL = Duration(minutes: 5);

  /// Get top selling menus for a restaurant (real-time with debounce and cache)
  /// Returns Stream of `List<MenuSaleRank>` sorted by sales quantity (descending)
  Stream<List<MenuSaleRank>> getTopSellingMenus(
    String restaurantId, {
    int limit = 5,
  }) {
    debugPrint(
      '🔥 [MenuSalesService] Starting getTopSellingMenus for restaurant: $restaurantId',
    );

    // Query all paid orders for this restaurant
    // Note: Using composite query without orderBy to avoid index requirements
    final ordersQuery = _firestore
        .collection('orders')
        .where('restaurantId', isEqualTo: restaurantId)
        .where('status', isEqualTo: 'paid')
        .snapshots();

    // Use StreamController to add debounce
    final controller = StreamController<List<MenuSaleRank>>();
    StreamSubscription<QuerySnapshot>? subscription;
    
    subscription = ordersQuery.listen((snapshot) {
      // Cancel previous timer
      _debounceTimers[restaurantId]?.cancel();
      
      // Create new debounce timer (300ms delay)
      _debounceTimers[restaurantId] = Timer(const Duration(milliseconds: 300), () {
        final ranks = _calculateRanks(snapshot, restaurantId, limit);
        if (!controller.isClosed) {
          controller.add(ranks);
        }
      });
    }, onError: (error) {
      if (!controller.isClosed) {
        controller.addError(error);
      }
    });

    // Cleanup on cancel
    controller.onCancel = () {
      subscription?.cancel();
      _debounceTimers[restaurantId]?.cancel();
    };

    return controller.stream;
  }

  /// Calculate ranks from snapshot (with cache support)
  List<MenuSaleRank> _calculateRanks(
    QuerySnapshot snapshot,
    String restaurantId,
    int limit,
  ) {
    try {
      // Check cache first (if valid)
      final cacheKey = '$restaurantId:$limit';
      final cacheTimestamp = _cacheTimestamps[cacheKey];
      if (cacheTimestamp != null && 
          DateTime.now().difference(cacheTimestamp) < _cacheTTL &&
          _rankCache.containsKey(cacheKey)) {
        debugPrint('🔥 [MenuSalesService] Using cached ranks for: $restaurantId');
        return _rankCache[cacheKey]!;
      }

      debugPrint(
        '🔥 [MenuSalesService] Orders query result: ${snapshot.docs.length} paid orders',
      );

      // Calculate sales for each menu
      final salesMap = <String, int>{};

      for (var doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        final items = data['items'] as List<dynamic>? ?? [];

        for (var item in items) {
          final itemMap = item as Map<String, dynamic>? ?? {};
          final menuId = itemMap['menuId'] as String? ?? '';
          final quantity = (itemMap['quantity'] as num?)?.toInt() ?? 0;

          if (menuId.isNotEmpty && quantity > 0) {
            salesMap[menuId] = (salesMap[menuId] ?? 0) + quantity;
          }
        }
      }

      debugPrint(
        '🔥 [MenuSalesService] Calculated sales for ${salesMap.length} unique menus',
      );

      // Update cache
      _salesCache[restaurantId] = salesMap;

      // Convert to list of MenuSaleRank and sort by quantity (descending)
      final ranks = salesMap.entries
          .map(
            (entry) => MenuSaleRank(
              menuId: entry.key,
              totalQuantity: entry.value,
            ),
          )
          .toList()
        ..sort((a, b) => b.totalQuantity.compareTo(a.totalQuantity));

      final topRanks = ranks.take(limit).toList();

      debugPrint(
        '🔥 [MenuSalesService] Top $limit menus: ${topRanks.map((r) => '${r.menuId}(${r.totalQuantity})').join(', ')}',
      );

      // Update rank cache
      _rankCache[cacheKey] = topRanks;
      _cacheTimestamps[cacheKey] = DateTime.now();

      // Return top N menus
      return topRanks;
    } catch (e, stackTrace) {
      debugPrint('⚠️ [MenuSalesService] Error calculating sales: $e');
      _logger.error(
        'Error calculating menu sales',
        error: e,
        stackTrace: stackTrace,
        data: {'restaurantId': restaurantId},
      );
      return [];
    }
  }

  /// Get sales count for a specific menu (from cache if available)
  int getMenuSalesCount(String restaurantId, String menuId) {
    return _salesCache[restaurantId]?[menuId] ?? 0;
  }

  /// Get rank for a specific menu (1-based, 0 means not in top list)
  /// Returns 0 if menu is not in top selling list
  Future<int> getMenuRank(String restaurantId, String menuId) async {
    try {
      final topMenus = await getTopSellingMenus(
        restaurantId,
        limit: 100,
      ).first.timeout(const Duration(seconds: 5));

      final index = topMenus.indexWhere((rank) => rank.menuId == menuId);
      return index >= 0 ? index + 1 : 0;
    } catch (e) {
      debugPrint('⚠️ [MenuSalesService] Error getting menu rank: $e');
      return 0;
    }
  }

  /// Dispose cache for a restaurant (stream will auto-dispose when not listened)
  void dispose(String restaurantId) {
    _salesCache.remove(restaurantId);
    _debounceTimers[restaurantId]?.cancel();
    _debounceTimers.remove(restaurantId);
    // Remove all cache entries for this restaurant
    _rankCache.removeWhere((key, value) => key.startsWith('$restaurantId:'));
    _cacheTimestamps.removeWhere((key, value) => key.startsWith('$restaurantId:'));
  }

  /// Clear all cache
  void disposeAll() {
    _salesCache.clear();
    _rankCache.clear();
    _cacheTimestamps.clear();
    // Cancel all timers
    for (var timer in _debounceTimers.values) {
      timer.cancel();
    }
    _debounceTimers.clear();
  }
  
  /// Cleanup old cache entries (call periodically)
  void cleanupOldCache() {
    final now = DateTime.now();
    _cacheTimestamps.removeWhere((key, timestamp) {
      if (now.difference(timestamp) > _cacheTTL) {
        _rankCache.remove(key);
        return true;
      }
      return false;
    });
  }
}

/// Model สำหรับเก็บข้อมูลยอดขายและอันดับของเมนู
class MenuSaleRank {
  final String menuId;
  final int totalQuantity; // จำนวนที่ขายได้ทั้งหมด

  MenuSaleRank({required this.menuId, required this.totalQuantity});

  @override
  String toString() =>
      'MenuSaleRank(menuId: $menuId, totalQuantity: $totalQuantity)';

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MenuSaleRank &&
          runtimeType == other.runtimeType &&
          menuId == other.menuId &&
          totalQuantity == other.totalQuantity;

  @override
  int get hashCode => menuId.hashCode ^ totalQuantity.hashCode;
}
