import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:flutter/foundation.dart';
import 'logger_service.dart';

/// Production-ready Analytics Service
/// Integrate with Firebase Analytics สำหรับ tracking user behavior
class AnalyticsService {
  static final AnalyticsService _instance = AnalyticsService._internal();
  factory AnalyticsService() => _instance;
  AnalyticsService._internal();

  FirebaseAnalytics? _analytics;
  bool _enabled = false;

  /// Initialize Analytics Service
  Future<void> initialize() async {
    try {
      _analytics = FirebaseAnalytics.instance;
      _enabled = true;
      debugPrint('✅ Firebase Analytics enabled');

      // Analytics collection is enabled by default
      // User ID will be set when user logs in
    } catch (e) {
      debugPrint('⚠️ Analytics initialization failed: $e');
      _enabled = false;
    }
  }

  /// Log screen view
  Future<void> logScreenView({
    required String screenName,
    String? screenClass,
    Map<String, Object>? parameters,
  }) async {
    if (!_enabled || _analytics == null) return;

    try {
      await _analytics!.logScreenView(
        screenName: screenName,
        screenClass: screenClass ?? screenName,
        parameters: parameters,
      );
    } catch (e) {
      logger.debug('Failed to log screen view: $e');
    }
  }

  /// Log login event
  Future<void> logLogin({String? method}) async {
    if (!_enabled || _analytics == null) return;

    try {
      await _analytics!.logLogin(loginMethod: method ?? 'email');
    } catch (e) {
      logger.debug('Failed to log login: $e');
    }
  }

  /// Log sign up event
  Future<void> logSignUp({String? method}) async {
    if (!_enabled || _analytics == null) return;

    try {
      await _analytics!.logSignUp(signUpMethod: method ?? 'email');
    } catch (e) {
      logger.debug('Failed to log sign up: $e');
    }
  }

  /// Log custom event
  Future<void> logEvent({
    required String name,
    Map<String, Object>? parameters,
  }) async {
    if (!_enabled || _analytics == null) return;

    try {
      await _analytics!.logEvent(name: name, parameters: parameters);
    } catch (e) {
      logger.debug('Failed to log event: $e');
    }
  }

  /// Set user ID (call when user logs in)
  Future<void> setUserId(String? userId) async {
    if (!_enabled || _analytics == null) return;

    try {
      await _analytics!.setUserId(id: userId);
    } catch (e) {
      logger.debug('Failed to set user ID: $e');
    }
  }

  /// Set user property
  Future<void> setUserProperty({
    required String name,
    required String? value,
  }) async {
    if (!_enabled || _analytics == null) return;

    try {
      await _analytics!.setUserProperty(name: name, value: value);
    } catch (e) {
      logger.debug('Failed to set user property: $e');
    }
  }

  /// Log order created event
  Future<void> logOrderCreated({
    required String orderId,
    required String restaurantId,
    required double totalPrice,
    required int itemCount,
  }) async {
    await logEvent(
      name: 'order_created',
      parameters: {
        'order_id': orderId,
        'restaurant_id': restaurantId,
        'total_price': totalPrice,
        'item_count': itemCount,
        'currency': 'THB',
      },
    );
  }

  /// Log menu viewed event
  Future<void> logMenuViewed({
    required String menuId,
    required String restaurantId,
  }) async {
    await logEvent(
      name: 'menu_viewed',
      parameters: {'menu_id': menuId, 'restaurant_id': restaurantId},
    );
  }

  /// Log post created event
  Future<void> logPostCreated({
    required String postId,
    bool hasImage = false,
  }) async {
    await logEvent(
      name: 'post_created',
      parameters: {'post_id': postId, 'has_image': hasImage},
    );
  }

  /// Log search event
  Future<void> logSearch({required String searchTerm, String? category}) async {
    await logEvent(
      name: 'search',
      parameters: {
        'search_term': searchTerm,
        if (category != null) 'category': category,
      },
    );
  }
}

/// Global analytics instance
final analytics = AnalyticsService();
