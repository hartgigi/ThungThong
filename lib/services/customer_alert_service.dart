import 'package:flutter/foundation.dart';
import 'customer_alert_platform_stub.dart'
    if (dart.library.io) 'customer_alert_platform_io.dart'
    if (dart.library.html) 'customer_alert_platform_web.dart';

class CustomerAlertService {
  static bool _alertsEnabled = !kIsWeb;

  static bool get isEnabled => _alertsEnabled;

  static Future<void> enableAlerts() async {
    await platformPrimeCustomerAlert();
    _alertsEnabled = true;
  }

  static Future<void> playAlert() async {
    if (!_alertsEnabled) return;
    await platformPlayCustomerAlert();
  }
}

