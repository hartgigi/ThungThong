import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

/// Service สำหรับตรวจสอบสถานะการเชื่อมต่อเครือข่าย
/// และจัดการ timeout/retry logic
class NetworkService {
  static final NetworkService _instance = NetworkService._internal();
  factory NetworkService() => _instance;
  NetworkService._internal();

  final Connectivity _connectivity = Connectivity();
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  ConnectivityResult _currentStatus = ConnectivityResult.none;
  bool _isConnected = false;

  ConnectivityResult get currentStatus => _currentStatus;
  bool get isConnected => _isConnected;

  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();
  Stream<bool> get connectionStream => _connectionController.stream;

  /// เริ่มต้น monitoring การเชื่อมต่อ
  Future<void> initialize() async {
    try {
      // ตรวจสอบสถานะเริ่มต้น
      final results = await _connectivity.checkConnectivity();
      _updateConnectionStatus(results);

      // ฟังการเปลี่ยนแปลงสถานะ
      _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
        (List<ConnectivityResult> results) {
          _updateConnectionStatus(results);
        },
        onError: (error) {
          debugPrint('Connectivity error: $error');
        },
      );
    } catch (e) {
      debugPrint('Error initializing NetworkService: $e');
    }
  }

  void _updateConnectionStatus(List<ConnectivityResult> results) {
    _currentStatus = results.isNotEmpty
        ? results.first
        : ConnectivityResult.none;
    final wasConnected = _isConnected;
    _isConnected = _currentStatus != ConnectivityResult.none;

    if (wasConnected != _isConnected) {
      _connectionController.add(_isConnected);
      debugPrint(
        '🌐 Network status changed: ${_isConnected ? "Connected" : "Disconnected"}',
      );
    }
  }

  /// ตรวจสอบว่ามีการเชื่อมต่อหรือไม่
  Future<bool> checkConnection() async {
    try {
      final results = await _connectivity.checkConnectivity();
      _updateConnectionStatus(results);
      return _isConnected;
    } catch (e) {
      debugPrint('Error checking connection: $e');
      return false;
    }
  }

  /// รอให้มีการเชื่อมต่อ (timeout หลังจาก 30 วินาที)
  Future<bool> waitForConnection({
    Duration timeout = const Duration(seconds: 30),
  }) async {
    if (_isConnected) return true;

    final completer = Completer<bool>();
    Timer? timeoutTimer;
    StreamSubscription<bool>? subscription;

    timeoutTimer = Timer(timeout, () {
      subscription?.cancel();
      if (!completer.isCompleted) {
        completer.complete(false);
      }
    });

    subscription = connectionStream.listen((connected) {
      if (connected && !completer.isCompleted) {
        timeoutTimer?.cancel();
        subscription?.cancel();
        completer.complete(true);
      }
    });

    // ตรวจสอบทันทีอีกครั้ง
    if (await checkConnection()) {
      // หลังจาก assign แล้ว timeoutTimer และ subscription ไม่ควรเป็น null
      timeoutTimer.cancel();
      subscription.cancel();
      return true;
    }

    return completer.future;
  }

  void dispose() {
    _connectivitySubscription?.cancel();
    _connectionController.close();
  }
}

/// Helper function สำหรับ retry operations ด้วย exponential backoff
Future<T> retryWithBackoff<T>({
  required Future<T> Function() operation,
  int maxRetries = 3,
  Duration initialDelay = const Duration(milliseconds: 500),
  double backoffMultiplier = 2.0,
  Duration maxDelay = const Duration(seconds: 10),
  bool Function(Object?)? shouldRetry,
}) async {
  int attempt = 0;
  Duration delay = initialDelay;

  while (attempt < maxRetries) {
    try {
      return await operation();
    } catch (e) {
      attempt++;

      // ตรวจสอบว่าควร retry หรือไม่
      if (shouldRetry != null && !shouldRetry(e)) {
        rethrow;
      }

      if (attempt >= maxRetries) {
        rethrow;
      }

      // รอก่อน retry ด้วย exponential backoff
      await Future.delayed(delay);
      final nextDelayMs = (delay.inMilliseconds * backoffMultiplier).round();
      final nextDelay = Duration(milliseconds: nextDelayMs);
      delay = nextDelay.inMilliseconds > maxDelay.inMilliseconds
          ? maxDelay
          : nextDelay;

      debugPrint(
        '🔄 Retrying operation (attempt $attempt/$maxRetries) after ${delay.inMilliseconds}ms',
      );
    }
  }

  throw Exception('Max retries exceeded');
}

/// Helper function สำหรับ timeout operations
Future<T> withTimeout<T>(
  Future<T> Function() operation, {
  Duration timeout = const Duration(seconds: 15),
  String? timeoutMessage,
}) async {
  try {
    return await operation().timeout(
      timeout,
      onTimeout: () {
        throw TimeoutException(
          timeoutMessage ??
              'Operation timed out after ${timeout.inSeconds} seconds',
          timeout,
        );
      },
    );
  } on TimeoutException {
    rethrow;
  } catch (e) {
    rethrow;
  }
}

/// TimeoutException class
class TimeoutException implements Exception {
  final String message;
  final Duration timeout;

  TimeoutException(this.message, this.timeout);

  @override
  String toString() => message;
}
