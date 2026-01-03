import 'dart:async';
import 'package:flutter/foundation.dart';
import 'network_service.dart';

/// Wrapper สำหรับ Firestore streams ที่จัดการ connection issues และ auto-recovery
class ResilientStream<T> {
  final Stream<T> Function() _streamFactory;
  final T? Function(dynamic)? _errorFallback;
  StreamSubscription<T>? _subscription;
  StreamController<T>? _controller;
  bool _isDisposed = false;
  int _reconnectAttempts = 0;
  static const int _maxReconnectAttempts = 5;
  static const Duration _reconnectDelay = Duration(seconds: 3);
  Timer? _reconnectTimer;

  ResilientStream(this._streamFactory, {T? Function(dynamic)? errorFallback})
    : _errorFallback = errorFallback;

  Stream<T> get stream {
    _controller ??= StreamController<T>.broadcast();
    _startListening();
    return _controller?.stream ?? const Stream.empty();
  }

  void _startListening() {
    if (_isDisposed || _subscription != null) return;

    try {
      final stream = _streamFactory();
      _subscription = stream.listen(
        (data) {
          _reconnectAttempts = 0; // Reset on success
          _controller?.add(data);
        },
        onError: (error) {
          debugPrint('⚠️ Stream error: $error');

          // ถ้ามี fallback ให้ใช้ fallback
          if (_errorFallback != null) {
            try {
              final fallbackData = _errorFallback(error);
              if (fallbackData != null) {
                _controller?.add(fallbackData);
                return; // ถ้า fallback สำเร็จ ไม่ต้อง reconnect
              }
            } catch (e) {
              debugPrint('Error in fallback: $e');
            }
          }

          // พยายาม reconnect
          _scheduleReconnect(error);
        },
        onDone: () {
          debugPrint('Stream done, attempting reconnect...');
          _scheduleReconnect(null);
        },
        cancelOnError: false,
      );
    } catch (e) {
      debugPrint('Error creating stream: $e');
      _scheduleReconnect(e);
    }
  }

  void _scheduleReconnect(dynamic error) {
    if (_isDisposed) return;

    _subscription?.cancel();
    _subscription = null;
    _reconnectTimer?.cancel();

    if (_reconnectAttempts >= _maxReconnectAttempts) {
      debugPrint('❌ Max reconnect attempts reached');
      return;
    }

    _reconnectAttempts++;
    final delay = _reconnectDelay * _reconnectAttempts;
    debugPrint(
      '🔄 Scheduling reconnect (attempt $_reconnectAttempts/$_maxReconnectAttempts) in ${delay.inSeconds}s...',
    );

    _reconnectTimer = Timer(delay, () {
      if (!_isDisposed) {
        _handleReconnect(error);
      }
    });
  }

  Future<void> _handleReconnect(dynamic error) async {
    if (_isDisposed) return;

    // ตรวจสอบการเชื่อมต่อก่อน reconnect
    final networkService = NetworkService();
    final isConnected = await networkService.checkConnection();

    if (!isConnected) {
      debugPrint('📡 No connection, waiting for network...');
      final connected = await networkService.waitForConnection(
        timeout: const Duration(seconds: 30),
      );
      if (!connected) {
        debugPrint('❌ Network timeout, will retry later');
        _scheduleReconnect(error);
        return;
      }
    }

    debugPrint('✅ Reconnecting stream...');
    _startListening();
  }

  void dispose() {
    _isDisposed = true;
    _reconnectTimer?.cancel();
    _subscription?.cancel();
    _subscription = null;
    _controller?.close();
    _controller = null;
  }
}
