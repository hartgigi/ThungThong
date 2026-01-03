import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../models/table_model.dart';
import '../../models/restaurant_model.dart';
import '../../services/database_service.dart';
import 'menu_view_screen.dart';

class WebGuestEntryScreen extends StatefulWidget {
  const WebGuestEntryScreen({super.key});

  @override
  State<WebGuestEntryScreen> createState() => _WebGuestEntryScreenState();
}

class _WebGuestEntryScreenState extends State<WebGuestEntryScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  TableModel? _table;
  RestaurantModel? _restaurant;

  @override
  void initState() {
    super.initState();
    _initFromUrl();
  }

  Future<void> _initFromUrl() async {
    final uri = Uri.base;
    final qrCodeData = uri.queryParameters['code'];
    final tableId = uri.queryParameters['tableId'];

    if ((qrCodeData == null || qrCodeData.isEmpty) &&
        (tableId == null || tableId.isEmpty)) {
      setState(() {
        _isLoading = false;
        _errorMessage =
            'ไม่พบรหัสโต๊ะในลิงก์ กรุณาสแกน QR Code จากโต๊ะอีกครั้ง';
      });
      return;
    }

    try {
      TableModel? table;
      if (tableId != null && tableId.isNotEmpty) {
        table = await DatabaseService().getTableById(tableId);
      }
      if (table == null && qrCodeData != null && qrCodeData.isNotEmpty) {
        table = await DatabaseService().resolveTableFromQrPayload(qrCodeData);
      }

      if (table == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'ไม่พบข้อมูลโต๊ะ กรุณาสแกน QR Code อีกครั้ง';
        });
        return;
      }

      final restaurant =
          await DatabaseService().getRestaurant(table.restaurantId);

      setState(() {
        _table = table;
        _restaurant = restaurant;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
        _errorMessage = 'เกิดข้อผิดพลาด: ${e.toString()}';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    if (_errorMessage != null) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('สั่งอาหารออนไลน์'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline, size: 72, color: Colors.red),
                const SizedBox(height: 24),
                Text(
                  _errorMessage!,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                if (kIsWeb)
                  const Text(
                    'ตรวจสอบว่า QR Code ที่สแกนเป็นลิงก์จากร้านนี้หรือไม่',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Colors.grey),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    if (_table == null) {
      return const Scaffold(
        body: Center(child: Text('ไม่พบข้อมูลโต๊ะ')),
      );
    }

    return MenuViewScreen(
      table: _table!,
      restaurant: _restaurant,
    );
  }
}

