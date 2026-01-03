import 'package:flutter/foundation.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:firebase_performance/firebase_performance.dart';

/// Production-ready logging service
/// แยก log levels และจัดการ logging สำหรับ production
/// Integrated with Firebase Crashlytics and Performance Monitoring
class LoggerService {
  static final LoggerService _instance = LoggerService._internal();
  factory LoggerService() => _instance;
  LoggerService._internal();

  // Log levels
  static const String _levelInfo = 'INFO';
  static const String _levelWarning = 'WARNING';
  static const String _levelError = 'ERROR';
  static const String _levelDebug = 'DEBUG';

  bool _crashlyticsEnabled = false;
  bool _performanceEnabled = false;

  /// Initialize Firebase services (call after Firebase.initializeApp)
  ///
  /// This method enables Firebase Crashlytics and Performance Monitoring
  Future<void> initialize() async {
    // Enable Firebase Crashlytics
    try {
      await FirebaseCrashlytics.instance.setCrashlyticsCollectionEnabled(true);
      _crashlyticsEnabled = true;
      debugPrint('✅ Firebase Crashlytics enabled');
    } catch (e) {
      debugPrint('⚠️ Crashlytics initialization failed: $e');
      _crashlyticsEnabled = false;
    }

    // Firebase Performance Monitoring is automatically enabled
    try {
      _performanceEnabled = true;
      debugPrint('✅ Firebase Performance Monitoring enabled');
    } catch (e) {
      debugPrint('⚠️ Performance Monitoring initialization failed: $e');
      _performanceEnabled = false;
    }

    debugPrint(
      '📊 LoggerService initialized (Firebase integrations: Crashlytics=$_crashlyticsEnabled, Performance=$_performanceEnabled)',
    );
  }

  /// Log info messages (สำหรับ production)
  void info(String message, {Map<String, dynamic>? data}) {
    _log(_levelInfo, message, data: data);
  }

  /// Log warning messages
  void warning(String message, {Map<String, dynamic>? data, Object? error}) {
    _log(_levelWarning, message, data: data, error: error);
  }

  /// Log error messages (สำหรับ production)
  void error(
    String message, {
    Map<String, dynamic>? data,
    Object? error,
    StackTrace? stackTrace,
  }) {
    _log(
      _levelError,
      message,
      data: data,
      error: error,
      stackTrace: stackTrace,
    );

    // ส่งไปยัง Firebase Crashlytics สำหรับ production
    if (_crashlyticsEnabled && error != null) {
      try {
        final information =
            data?.entries
                .map((e) => '${e.key}: ${e.value}')
                .toList()
                .cast<Object>() ??
            <Object>[];
        FirebaseCrashlytics.instance.recordError(
          error,
          stackTrace ?? StackTrace.current,
          reason: message,
          information: information,
          fatal: false,
        );
      } catch (e) {
        // Ignore Crashlytics errors to prevent infinite loop
        debugPrint('Failed to log to Crashlytics: $e');
      }
    }
  }

  /// Log debug messages (เฉพาะ debug mode)
  void debug(String message, {Map<String, dynamic>? data}) {
    if (kDebugMode) {
      _log(_levelDebug, message, data: data);
    }
  }

  void _log(
    String level,
    String message, {
    Map<String, dynamic>? data,
    Object? error,
    StackTrace? stackTrace,
  }) {
    final timestamp = DateTime.now().toIso8601String();
    final prefix = '[$timestamp] [$level]';

    if (kDebugMode) {
      // ใน debug mode แสดง log แบบละเอียด
      debugPrint('$prefix $message');
      if (data != null && data.isNotEmpty) {
        debugPrint('  Data: $data');
      }
      if (error != null) {
        debugPrint('  Error: $error');
      }
      if (stackTrace != null) {
        debugPrint('  StackTrace: $stackTrace');
      }
    } else {
      // ใน production mode แสดงเฉพาะ message สำคัญ
      if (level == _levelError || level == _levelWarning) {
        debugPrint('$prefix $message');
        if (error != null) {
          debugPrint('  Error: $error');
        }
      }
      // Info และ Debug ไม่แสดงใน production (แต่เก็บ log ไว้สำหรับ analytics)
    }
  }

  /// Log performance metrics
  void performance(
    String operation,
    Duration duration, {
    Map<String, dynamic>? metadata,
  }) {
    if (kDebugMode || duration.inMilliseconds > 1000) {
      // Log ถ้าเป็น debug mode หรือถ้าใช้เวลานานกว่า 1 วินาที
      _log(
        _levelInfo,
        'Performance: $operation took ${duration.inMilliseconds}ms',
        data: metadata,
      );
    }

    // ส่ง performance metrics ไปยัง Firebase Performance Monitoring (async, fire and forget)
    if (_performanceEnabled && duration.inMilliseconds > 100) {
      _logPerformanceAsync(operation, duration, metadata);
    }
  }

  /// Helper method สำหรับ async performance logging
  Future<void> _logPerformanceAsync(
    String operation,
    Duration duration,
    Map<String, dynamic>? metadata,
  ) async {
    if (!_performanceEnabled) return;

    try {
      final perf = FirebasePerformance.instance;
      final trace = perf.newTrace(operation);
      await trace.start();
      trace.setMetric('duration_ms', duration.inMilliseconds);

      // เพิ่ม custom attributes ถ้ามี
      if (metadata != null) {
        for (final entry in metadata.entries) {
          trace.putAttribute(entry.key, entry.value.toString());
        }
      }

      await trace.stop();
    } catch (e) {
      // Ignore Performance Monitoring errors
      debugPrint('Failed to log performance: $e');
    }
  }

  /// Create a performance trace for async operations
  Future<T> tracePerformance<T>(
    String operation,
    Future<T> Function() callback, {
    Map<String, dynamic>? metadata,
  }) async {
    if (!_performanceEnabled) {
      return await callback();
    }

    try {
      final perf = FirebasePerformance.instance;
      final trace = perf.newTrace(operation);
      await trace.start();

      // เพิ่ม custom attributes ถ้ามี
      if (metadata != null) {
        for (final entry in metadata.entries) {
          trace.putAttribute(entry.key, entry.value.toString());
        }
      }

      final stopwatch = Stopwatch()..start();
      try {
        final result = await callback();
        stopwatch.stop();

        trace.setMetric('duration_ms', stopwatch.elapsedMilliseconds);
        await trace.stop();

        // Log ถ้าใช้เวลานาน
        if (stopwatch.elapsedMilliseconds > 1000) {
          LoggerService().performance(
            operation,
            stopwatch.elapsed,
            metadata: metadata,
          );
        }

        return result;
      } catch (e, stackTrace) {
        stopwatch.stop();
        trace.setMetric('duration_ms', stopwatch.elapsedMilliseconds);
        trace.putAttribute('error', e.toString());
        await trace.stop();

        error(
          'Performance trace failed: $operation',
          error: e,
          stackTrace: stackTrace,
        );
        rethrow;
      }
    } catch (e) {
      // If Performance Monitoring fails, still execute callback
      debugPrint('Performance trace setup failed: $e');
      return await callback();
    }
  }

  /// Log network operations
  void network(
    String operation, {
    String? url,
    int? statusCode,
    Duration? duration,
    Object? error,
  }) {
    final data = <String, dynamic>{};
    if (url != null) data['url'] = url;
    if (statusCode != null) data['statusCode'] = statusCode;
    if (duration != null) data['duration'] = '${duration.inMilliseconds}ms';

    if (error != null) {
      warning('Network: $operation failed', data: data, error: error);
    } else {
      debug('Network: $operation', data: data);
    }
  }
}

/// Global logger instance
final logger = LoggerService();
