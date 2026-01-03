import 'package:flutter/foundation.dart';

// Provider สำหรับจัดการ filter state ของ stock list
class StockFilterProvider with ChangeNotifier {
  String _filterType = 'all'; // all, low, veryLow

  String get filterType => _filterType;

  void setFilter(String filterType) {
    if (_filterType != filterType) {
      _filterType = filterType;
      notifyListeners();
    }
  }
}
