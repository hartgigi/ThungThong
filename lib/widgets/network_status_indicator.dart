import 'dart:async';
import 'package:flutter/material.dart';
import '../services/network_service.dart';
import '../theme/apple_theme.dart';

/// Widget สำหรับแสดงสถานะการเชื่อมต่อเครือข่าย
class NetworkStatusIndicator extends StatefulWidget {
  const NetworkStatusIndicator({super.key});

  @override
  State<NetworkStatusIndicator> createState() => _NetworkStatusIndicatorState();
}

class _NetworkStatusIndicatorState extends State<NetworkStatusIndicator> {
  final NetworkService _networkService = NetworkService();
  bool _isConnected = true;
  StreamSubscription<bool>? _subscription;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    _isConnected = await _networkService.checkConnection();
    setState(() {});

    _subscription = _networkService.connectionStream.listen((connected) {
      if (mounted) {
        setState(() {
          _isConnected = connected;
        });
      }
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isConnected) {
      return const SizedBox.shrink();
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: AppleTheme.spacingM,
        vertical: AppleTheme.spacingS,
      ),
      color: AppleTheme.systemRed,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.wifi_off,
            color: Colors.white,
            size: 16,
          ),
          const SizedBox(width: AppleTheme.spacingS),
          Expanded(
            child: Text(
              'ไม่มีการเชื่อมต่ออินเทอร์เน็ต - ทำงานในโหมดออฟไลน์',
              style: AppleTheme.caption1.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

