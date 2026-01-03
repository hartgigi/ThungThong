import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import '../../services/database_service.dart';
import '../../services/network_service.dart';
import '../../models/table_model.dart';
import '../../models/restaurant_model.dart';
import 'menu_view_screen.dart';

class ScanQrScreen extends StatefulWidget {
  const ScanQrScreen({super.key});

  @override
  State<ScanQrScreen> createState() => _ScanQrScreenState();
}

class _ScanQrScreenState extends State<ScanQrScreen> {
  final MobileScannerController _controller = MobileScannerController();
  bool _isProcessing = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _handleBarcode(BarcodeCapture capture) async {
    if (_isProcessing) return;

    final List<Barcode> barcodes = capture.barcodes;
    if (barcodes.isEmpty) return;

    final barcode = barcodes.first;
    if (barcode.rawValue == null) return;

    await _processQrCode(barcode.rawValue!);
  }

  Future<void> _processQrCode(String qrCodeData) async {
    setState(() {
      _isProcessing = true;
    });

    try {
      // ใช้ retry mechanism สำหรับ network errors
      final table = await retryWithBackoff<TableModel?>(
        operation: () => withTimeout<TableModel?>(
          () => DatabaseService().resolveTableFromQrPayload(qrCodeData),
          timeout: const Duration(seconds: 10),
          timeoutMessage: 'การสแกน QR Code ใช้เวลานานเกินไป',
        ),
        maxRetries: 3,
        initialDelay: const Duration(milliseconds: 500),
        shouldRetry: (error) {
          final errorStr = error.toString().toLowerCase();
          return errorStr.contains('network') ||
              errorStr.contains('timeout') ||
              errorStr.contains('unavailable') ||
              errorStr.contains('connection');
        },
      );

      if (table == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ไม่พบข้อมูลโต๊ะ QR อาจไม่ถูกต้องหรือหมดอายุ'),
              backgroundColor: Colors.orange,
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 3),
            ),
          );
        }
        setState(() {
          _isProcessing = false;
        });
        return;
      }

      // ดึงข้อมูลร้านด้วย retry
      final restaurant = await retryWithBackoff<RestaurantModel?>(
        operation: () => withTimeout<RestaurantModel?>(
          () => DatabaseService().getRestaurant(table.restaurantId),
          timeout: const Duration(seconds: 10),
          timeoutMessage: 'การโหลดข้อมูลร้านใช้เวลานานเกินไป',
        ),
        maxRetries: 3,
        initialDelay: const Duration(milliseconds: 500),
        shouldRetry: (error) {
          final errorStr = error.toString().toLowerCase();
          return errorStr.contains('network') ||
              errorStr.contains('timeout') ||
              errorStr.contains('unavailable');
        },
      );

      if (mounted) {
        setState(() {
          _isProcessing = false;
        });
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) =>
                MenuViewScreen(table: table, restaurant: restaurant),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        // แสดง error message ที่สั้นและเข้าใจง่าย
        String errorMessage = 'เกิดข้อผิดพลาดในการสแกน QR Code';
        
        final errorStr = e.toString().toLowerCase();
        if (errorStr.contains('network') || errorStr.contains('timeout')) {
          errorMessage = 'ไม่สามารถเชื่อมต่อได้ กรุณาตรวจสอบอินเทอร์เน็ต';
        } else if (errorStr.contains('unavailable')) {
          errorMessage = 'บริการไม่พร้อมใช้งานชั่วคราว กรุณาลองอีกครั้ง';
        } else if (errorStr.contains('permission')) {
          errorMessage = 'ไม่มีสิทธิ์เข้าถึงข้อมูล';
        }
        
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(errorMessage),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'ลองอีกครั้ง',
              textColor: Colors.white,
              onPressed: () {
                _processQrCode(qrCodeData);
              },
            ),
          ),
        );
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  Future<void> _pickImageFromGallery() async {
    try {
      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        imageQuality: 100,
      );

      if (image == null) return;

      setState(() {
        _isProcessing = true;
      });

      // ใช้ MobileScanner เพื่ออ่าน QR Code จากรูปภาพ
      final file = File(image.path);

      // ใช้ analyzeImage method จาก MobileScannerController
      // analyzeImage รับ String path และ return Future<BarcodeCapture?>
      final barcodeCapture = await _controller.analyzeImage(file.path);

      if (barcodeCapture == null || barcodeCapture.barcodes.isEmpty) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ไม่พบ QR Code ในรูปภาพ กรุณาเลือกรูปใหม่'),
            ),
          );
        }
        setState(() {
          _isProcessing = false;
        });
        return;
      }

      final barcode = barcodeCapture.barcodes.first;
      final qrCodeData = barcode.rawValue;
      if (qrCodeData == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ไม่สามารถอ่าน QR Code ได้ กรุณาเลือกรูปใหม่'),
            ),
          );
        }
        setState(() {
          _isProcessing = false;
        });
        return;
      }

      await _processQrCode(qrCodeData);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('เกิดข้อผิดพลาด: ${e.toString()}')),
        );
        setState(() {
          _isProcessing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('สแกน QR Code'),
        actions: [
          IconButton(
            icon: const Icon(Icons.photo_library),
            tooltip: 'เลือกรูปภาพ',
            onPressed: _isProcessing ? null : _pickImageFromGallery,
          ),
          IconButton(
            icon: const Icon(Icons.flash_on),
            tooltip: 'เปิด/ปิดไฟฉาย',
            onPressed: () => _controller.toggleTorch(),
          ),
          IconButton(
            icon: const Icon(Icons.camera_rear),
            tooltip: 'สลับกล้อง',
            onPressed: () => _controller.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(controller: _controller, onDetect: _handleBarcode),
          if (_isProcessing)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
          Positioned(
            bottom: 100,
            left: 0,
            right: 0,
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  margin: const EdgeInsets.symmetric(horizontal: 32),
                  decoration: BoxDecoration(
                    color: Colors.black54,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Text(
                    'วาง QR Code ไว้ในกรอบเพื่อสแกน',
                    style: TextStyle(color: Colors.white, fontSize: 16),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: _isProcessing ? null : _pickImageFromGallery,
                  icon: const Icon(Icons.photo_library),
                  label: const Text('เลือกรูปภาพ QR Code'),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 12,
                    ),
                    backgroundColor: Colors.deepOrange,
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
