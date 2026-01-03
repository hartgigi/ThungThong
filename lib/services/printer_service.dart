import 'dart:async';
// Conditional import for Socket - use stub on web
import 'socket_stub.dart'
    if (dart.library.io) 'dart:io' show Socket;

import 'package:flutter/foundation.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:printing/printing.dart';

import 'package:pdf/pdf.dart' as pdf;

import '../models/order_model.dart';
import '../models/printer_model.dart';
import '../models/restaurant_model.dart';
import 'printer_template_service.dart';

class PrinterService {
  final PrinterTemplateService _templateService = PrinterTemplateService();
  final NetworkInfo _networkInfo = NetworkInfo();

  Future<List<DiscoveredPrinter>> discoverNetworkPrinters({
    int port = 9100,
    Duration timeout = const Duration(milliseconds: 600),
  }) async {
    // บนเว็บไม่สามารถค้นหา network printer ได้
    if (kIsWeb) {
      debugPrint('⚠️ [Printer] Network printer discovery ไม่รองรับบนเว็บ');
      return [];
    }
    
    final wifiIP = await _networkInfo.getWifiIP();
    if (wifiIP == null || wifiIP.isEmpty) {
      return [];
    }
    final subnet = wifiIP.substring(0, wifiIP.lastIndexOf('.'));
    final futures = <Future<DiscoveredPrinter?>>[];

    for (var i = 1; i < 255; i++) {
      final host = '$subnet.$i';
      futures.add(_probeHost(host, port, timeout));
    }

    final results = await Future.wait(futures);
    return results.whereType<DiscoveredPrinter>().toList(growable: false);
  }

  Future<DiscoveredPrinter?> _probeHost(
    String host,
    int port,
    Duration timeout,
  ) async {
    // บนเว็บไม่รองรับ network printer discovery
    if (kIsWeb) {
      return null;
    }
    
    try {
      final socket = await Socket.connect(host, port, timeout: timeout);
      await socket.close();
      return DiscoveredPrinter(
        name: 'Printer $host',
        address: host,
        port: port,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> printOrder({
    required PrinterDevice printer,
    required OrderModel order,
    RestaurantModel? restaurant,
  }) async {
    if (printer.connectionType == PrinterConnectionType.network) {
      // บนเว็บไม่รองรับ network printing - ใช้ PDF printing แทน
      if (kIsWeb) {
        debugPrint('⚠️ [Printer] Network printing ไม่รองรับบนเว็บ - เปลี่ยนเป็น PDF printing');
        await Printing.layoutPdf(
          onLayout: (format) => _templateService.buildPdfReceipt(
            order: order,
            printer: printer,
            restaurant: restaurant,
            pageFormat: format,
          ),
        );
        return;
      }
      
      if (printer.host == null || printer.host!.isEmpty) {
        throw Exception('ยังไม่ได้ตั้งค่า IP ของเครื่องพิมพ์');
      }
      
      // 📊 LOG: เริ่มวัดเวลาการสร้าง receipt
      final buildReceiptStartTime = DateTime.now();
      debugPrint('📄 [Receipt Build] เริ่มสร้าง receipt สำหรับออเดอร์ ${order.id}');
      debugPrint('   ⏰ เริ่มเมื่อ: ${buildReceiptStartTime.toString().substring(11, 19)}');
      
      final bytes = await _templateService.buildNetworkReceipt(
        order: order,
        printer: printer,
        restaurant: restaurant,
      );
      
      // 📊 LOG: วัดเวลาที่ใช้ในการสร้าง receipt
      final buildReceiptEndTime = DateTime.now();
      final buildReceiptDuration = buildReceiptEndTime.difference(buildReceiptStartTime);
      final buildReceiptDurationSeconds = buildReceiptDuration.inMilliseconds / 1000.0;
      debugPrint('📄 [Receipt Build] สร้าง receipt เสร็จ');
      debugPrint('   ⏰ เสร็จเมื่อ: ${buildReceiptEndTime.toString().substring(11, 19)}');
      debugPrint('   ⚡ ใช้เวลา: ${buildReceiptDurationSeconds.toStringAsFixed(2)} วินาที');
      debugPrint('   📦 ขนาดข้อมูล: ${bytes.length} bytes');
      if (buildReceiptDurationSeconds > 5.0) {
        debugPrint('   ⚠️ ใช้เวลานานเกินไป! (มากกว่า 5 วินาที) - อาจเกิดจากการประมวลผลรูปภาพ');
      } else if (buildReceiptDurationSeconds > 2.0) {
        debugPrint('   ⚠️ ใช้เวลาค่อนข้างนาน (มากกว่า 2 วินาที)');
      } else {
        debugPrint('   ✅ เร็วมาก!');
      }
      
      await _sendToNetworkPrinter(
        host: printer.host!,
        port: printer.port ?? 9100,
        bytes: bytes,
      );
    } else {
      await Printing.layoutPdf(
        onLayout: (format) => _templateService.buildPdfReceipt(
          order: order,
          printer: printer,
          restaurant: restaurant,
          pageFormat: format,
        ),
      );
    }
  }

  Future<void> testPrinter({
    required PrinterDevice printer,
    RestaurantModel? restaurant,
  }) async {
    final fakeOrder = OrderModel(
      id: 'test',
      restaurantId: restaurant?.id ?? 'demo',
      tableId: 'test',
      tableNumber: 'TEST',
      items: [
        OrderItem(
          menuId: 'demo',
          menuName: 'ทดสอบการพิมพ์',
          price: 0,
          quantity: 1,
        ),
      ],
      totalPrice: 0,
      numberOfPeople: 0,
      orderType: OrderType.dineIn,
      status: OrderStatus.pending,
      createdAt: DateTime.now(),
    );

    if (printer.connectionType == PrinterConnectionType.network) {
      // บนเว็บไม่รองรับ network printing - ใช้ PDF printing แทน
      if (kIsWeb) {
        debugPrint('⚠️ [Printer] Network printing ไม่รองรับบนเว็บ - เปลี่ยนเป็น PDF printing');
        await Printing.layoutPdf(
          onLayout: (format) => _templateService.buildPdfReceipt(
            order: fakeOrder,
            printer: printer,
            restaurant: restaurant,
            isTest: true,
            pageFormat: format,
          ),
        );
        return;
      }
      
      final bytes = await _templateService.buildNetworkReceipt(
        order: fakeOrder,
        printer: printer,
        restaurant: restaurant,
        isTest: true,
      );
      await _sendToNetworkPrinter(
        host: printer.host!,
        port: printer.port ?? 9100,
        bytes: bytes,
      );
    } else {
      await Printing.layoutPdf(
        onLayout: (format) => _templateService.buildPdfReceipt(
          order: fakeOrder,
          printer: printer,
          restaurant: restaurant,
          isTest: true,
          pageFormat: format,
        ),
      );
    }
  }

  Future<Uint8List> buildPreview({
    required OrderModel order,
    required PrinterDevice printer,
    required pdf.PdfPageFormat format,
    RestaurantModel? restaurant,
  }) {
    return _templateService.buildPdfReceipt(
      order: order,
      printer: printer,
      restaurant: restaurant,
      pageFormat: format,
    );
  }

  Future<void> _sendToNetworkPrinter({
    required String host,
    required int port,
    required Uint8List bytes,
  }) async {
    // บนเว็บไม่รองรับ network printing
    if (kIsWeb) {
      throw UnsupportedError('Network printing ไม่รองรับบนเว็บ - กรุณาใช้ PDF printing แทน');
    }
    
    // 📊 LOG: เริ่มวัดเวลาการส่งข้อมูลไปยังเครื่องพิมพ์
    final sendStartTime = DateTime.now();
    debugPrint('📡 [Network Print] เริ่มส่งข้อมูลไปยังเครื่องพิมพ์ $host:$port');
    debugPrint('   ⏰ เริ่มเมื่อ: ${sendStartTime.toString().substring(11, 19)}');
    debugPrint('   📦 ขนาดข้อมูล: ${bytes.length} bytes');
    
    try {
      final connectStartTime = DateTime.now();
    final socket = await Socket.connect(
      host,
      port,
        timeout: const Duration(seconds: 3), // ลด timeout เป็น 3 วินาทีเพื่อความเร็ว (จาก 5 วินาที)
    );
      final connectDuration = DateTime.now().difference(connectStartTime);
      final connectDurationSeconds = connectDuration.inMilliseconds / 1000.0;
      debugPrint('   ✅ เชื่อมต่อสำเร็จ: ใช้เวลา ${connectDurationSeconds.toStringAsFixed(2)} วินาที');
    
    // ส่งข้อมูลทั้งหมด
      final sendDataStartTime = DateTime.now();
    socket.add(bytes);
    
    // รอให้ข้อมูลถูกส่งทั้งหมด
    await socket.flush();
      final sendDataDuration = DateTime.now().difference(sendDataStartTime);
      final sendDataDurationSeconds = sendDataDuration.inMilliseconds / 1000.0;
      debugPrint('   ✅ ส่งข้อมูลเสร็จ: ใช้เวลา ${sendDataDurationSeconds.toStringAsFixed(2)} วินาที');
    
    // รอสักครู่เพื่อให้เครื่องพิมพ์มีเวลาตัดกระดาษ (100ms)
    await Future.delayed(const Duration(milliseconds: 100));
    
    // ปิด connection
    await socket.close();
      
      // 📊 LOG: วัดเวลาทั้งหมดที่ใช้ในการส่งข้อมูล
      final sendEndTime = DateTime.now();
      final sendDuration = sendEndTime.difference(sendStartTime);
      final sendDurationSeconds = sendDuration.inMilliseconds / 1000.0;
      debugPrint('📡 [Network Print] ส่งข้อมูลเสร็จสิ้น');
      debugPrint('   ⏰ เสร็จเมื่อ: ${sendEndTime.toString().substring(11, 19)}');
      debugPrint('   ⚡ ใช้เวลาทั้งหมด: ${sendDurationSeconds.toStringAsFixed(2)} วินาที');
      if (sendDurationSeconds > 3.0) {
        debugPrint('   ⚠️ ใช้เวลานานเกินไป! (มากกว่า 3 วินาที)');
      } else if (sendDurationSeconds > 1.0) {
        debugPrint('   ⚠️ ใช้เวลาค่อนข้างนาน (มากกว่า 1 วินาที)');
      } else {
        debugPrint('   ✅ เร็วมาก!');
      }
    } catch (e) {
      final sendEndTime = DateTime.now();
      final sendDuration = sendEndTime.difference(sendStartTime);
      final sendDurationSeconds = sendDuration.inMilliseconds / 1000.0;
      
      // แสดง user-friendly error message
      String userMessage;
      if (e.toString().contains('No route to host') || 
          e.toString().contains('Network is unreachable')) {
        userMessage = 'ไม่สามารถเชื่อมต่อเครื่องพิมพ์ได้\nกรุณาตรวจสอบว่าเครื่องพิมพ์เปิดอยู่และเชื่อมต่อ network แล้ว';
      } else if (e.toString().contains('Connection refused')) {
        userMessage = 'เครื่องพิมพ์ปฏิเสธการเชื่อมต่อ\nกรุณาตรวจสอบ IP และ Port ของเครื่องพิมพ์';
      } else if (e.toString().contains('timeout')) {
        userMessage = 'การเชื่อมต่อเครื่องพิมพ์หมดเวลา\nกรุณาตรวจสอบการเชื่อมต่อ network';
      } else {
        userMessage = 'เกิดข้อผิดพลาดในการพิมพ์: ${e.toString().split(':').first}';
      }
      
      debugPrint('❌ [Network Print] เกิดข้อผิดพลาด: $userMessage');
      debugPrint('   ⏰ ล้มเหลวเมื่อ: ${sendEndTime.toString().substring(11, 19)}');
      debugPrint('   ⚡ ใช้เวลาก่อนล้มเหลว: ${sendDurationSeconds.toStringAsFixed(2)} วินาที');
      debugPrint('   🔍 Error type: ${e.runtimeType}');
      
      // เปลี่ยน exception เป็น user-friendly message
      throw Exception(userMessage);
    }
  }
}

