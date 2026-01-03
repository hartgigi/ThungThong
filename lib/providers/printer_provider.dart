import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart' as pdf;

import '../models/order_model.dart';
import '../models/printer_model.dart';
import '../models/restaurant_model.dart';
import '../services/database_service.dart';
import '../services/printer_repository.dart';
import '../services/printer_service.dart';
import '../services/printer_template_service.dart';

class PrinterProvider with ChangeNotifier {
  final PrinterRepository _repository = PrinterRepository();
  final DatabaseService _databaseService = DatabaseService();
  final PrinterService _printerService = PrinterService();
  final PrinterTemplateService _templateService = PrinterTemplateService();

  List<PrinterDevice> _printers = [];
  List<DiscoveredPrinter> _discoveredPrinters = [];
  bool _isScanning = false;
  bool _isBusy = false;
  String? _restaurantId;
  RestaurantModel? _restaurant;
  StreamSubscription<List<PrinterDevice>>? _printerSub;
  StreamSubscription<RestaurantModel?>? _restaurantSub;

  List<PrinterDevice> get printers => _printers;
  List<DiscoveredPrinter> get discoveredPrinters => _discoveredPrinters;
  bool get isScanning => _isScanning;
  bool get isBusy => _isBusy;
  String? get restaurantId => _restaurantId; // เพิ่ม getter สำหรับตรวจสอบ
  PrinterDevice? get defaultReceiptPrinter {
    try {
      return _printers.firstWhere((printer) => printer.defaultForReceipt);
    } catch (_) {
      return _printers.isNotEmpty ? _printers.first : null;
    }
  }

  Future<void> attachRestaurant(String? restaurantId) async {
    if (_restaurantId == restaurantId) return;
    _restaurantId = restaurantId;
    _printers = [];
    _discoveredPrinters = [];
    _printerSub?.cancel();
    _restaurantSub?.cancel();
    notifyListeners();

    if (restaurantId == null) {
      _restaurant = null;
      notifyListeners();
      return;
    }

    // Real-time sync สำหรับ printers
    _printerSub = _repository.streamPrinters(restaurantId).listen((event) {
      // บนเว็บ: กรอง network printers ออก (เพราะไม่รองรับบนเว็บ)
      if (kIsWeb) {
        _printers = event.where((printer) => 
          printer.connectionType != PrinterConnectionType.network
        ).toList();
      } else {
        _printers = event;
      }
      notifyListeners();
    });

    // Real-time sync สำหรับ restaurant data
    _restaurantSub = _databaseService.streamRestaurant(restaurantId).listen(
      (restaurant) {
        _restaurant = restaurant;
        notifyListeners();
        
        // ⚡ OPTIMIZATION: Pre-load โลโก้ล่วงหน้าเพื่อให้พิมพ์บิลเร็วขึ้น
        if (restaurant?.imageUrl != null && restaurant!.imageUrl!.isNotEmpty) {
          _preloadLogo(restaurant.imageUrl!);
        }
      },
      onError: (error) {
        debugPrint('Error syncing restaurant in PrinterProvider: $error');
      },
    );
  }

  Future<void> scanNetwork() async {
    if (_isScanning) return;
    _isScanning = true;
    notifyListeners();
    try {
      _discoveredPrinters = await _printerService.discoverNetworkPrinters();
    } finally {
      _isScanning = false;
      notifyListeners();
    }
  }

  Future<void> addPrinter(PrinterDevice printer) async {
    if (_restaurantId == null) {
      throw Exception('ยังไม่ได้ตั้งค่าร้านค้า');
    }
    if (_printers.length >= 5) {
      throw Exception('เชื่อมต่อได้สูงสุด 5 เครื่อง');
    }
    await _repository.addPrinter(_restaurantId!, printer);
  }

  Future<void> deletePrinter(String printerId) async {
    if (_restaurantId == null) return;
    await _repository.deletePrinter(_restaurantId!, printerId);
  }

  Future<void> setDefaultReceipt(String printerId) async {
    if (_restaurantId == null) return;
    await _repository.clearDefaults(_restaurantId!, receipt: true);
    final target =
        _printers.firstWhere((element) => element.id == printerId);
    await _repository.updatePrinter(
      _restaurantId!,
      target.copyWith(defaultForReceipt: true),
    );
  }

  Future<void> testPrinter(PrinterDevice printer) async {
    _isBusy = true;
    notifyListeners();
    try {
      await _printerService.testPrinter(
        printer: printer,
        restaurant: _restaurant,
      );
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  Future<void> printOrder(OrderModel order, PrinterDevice printer) async {
    _isBusy = true;
    notifyListeners();
    try {
      await _printerService.printOrder(
        printer: printer,
        order: order,
        restaurant: _restaurant,
      );
    } finally {
      _isBusy = false;
      notifyListeners();
    }
  }

  // พิมพ์บิลไปยังทุกเครื่องพิมพ์ที่เชื่อมต่อพร้อมกัน (ป้องกัน error ทุกจุด)
  /// [skipDuplicateCheck] - ถ้าเป็น true จะข้ามการตรวจสอบ duplicate (สำหรับ manual print ที่ต้องการพิมพ์ซ้ำ)
  Future<Map<String, bool>> printOrderToAllPrinters(
    OrderModel order, {
    bool skipDuplicateCheck = false,
  }) async {
    // ตรวจสอบเงื่อนไขเบื้องต้น - return แบบเงียบ ๆ ถ้าไม่มีเครื่องพิมพ์
    if (_printers.isEmpty) {
      debugPrint('⚠️ [Print] ไม่มีเครื่องพิมพ์ที่เชื่อมต่อ - ข้ามการพิมพ์');
      return {}; // return empty map แทน throw error
    }

    if (_restaurant == null) {
      debugPrint('⚠️ [Print] ยังไม่ได้โหลดข้อมูลร้าน - ข้ามการพิมพ์');
      return {}; // return empty map แทน throw error
    }

    // ตรวจสอบ order ว่ามีข้อมูลครบหรือไม่
    if (order.id.isEmpty || order.items.isEmpty) {
      debugPrint('⚠️ [Print] ออเดอร์ไม่สมบูรณ์ - ข้ามการพิมพ์');
      return {}; // return empty map แทน throw error
    }

    // ตรวจสอบ duplicate (ถ้าไม่ skip) - ใช้ Firestore transaction เพื่อป้องกันการพิมพ์ซ้ำจากหลายเครื่อง
    if (!skipDuplicateCheck) {
      debugPrint('🔒 [Print] ตรวจสอบ duplicate สำหรับออเดอร์ ${order.id}');
      final canPrint = await _databaseService.markOrderAsPrinted(order.id);
      
      if (!canPrint) {
        debugPrint('⚠️ [Print] ออเดอร์ ${order.id} ถูกพิมพ์ไปแล้วโดยเครื่องอื่น - ข้ามการพิมพ์ซ้ำ');
        return {}; // return empty map แทน throw error
      }
      
      debugPrint('✅ [Print] เครื่องนี้ได้รับสิทธิ์พิมพ์ออเดอร์ ${order.id}');
    } else {
      debugPrint('⚠️ [Print] ข้ามการตรวจสอบ duplicate (skipDuplicateCheck=true) - สำหรับ manual print');
    }

    // เก็บผลลัพธ์การพิมพ์แต่ละเครื่อง
    final printResults = <String, bool>{};
    int successCount = 0;
    int failCount = 0;

    // 📊 LOG: เริ่มวัดเวลาการพิมพ์
    final printStartTime = DateTime.now();
    debugPrint('🖨️ [Print Time] เริ่มพิมพ์บิลออเดอร์ ${order.id} (โต๊ะ ${order.tableNumber})');
    debugPrint('   ⏰ เริ่มพิมพ์เมื่อ: ${printStartTime.toString().substring(11, 19)}');

    _isBusy = true;
    notifyListeners();

    try {
      // สร้าง list ของ futures สำหรับพิมพ์แต่ละเครื่อง (isolated error handling)
      // บนเว็บ: กรอง network printers ออก (เพราะไม่รองรับบนเว็บ)
      final printersToPrint = kIsWeb 
        ? _printers.where((p) => p.connectionType != PrinterConnectionType.network).toList()
        : _printers;
      
      final printFutures = printersToPrint.map((printer) async {
        // ตรวจสอบ printer ว่ามีข้อมูลครบหรือไม่
        if (printer.id.isEmpty || printer.name.isEmpty) {
          debugPrint('⚠️ [Print] เครื่องพิมพ์ ${printer.id} ไม่สมบูรณ์ - ข้าม');
          printResults[printer.id] = false;
          failCount++;
          return;
        }

        try {
          // ตรวจสอบ restaurant อีกครั้งก่อนพิมพ์ (ป้องกัน null)
          if (_restaurant == null) {
            debugPrint('⚠️ [Print] ข้อมูลร้านเป็น null - ข้าม ${printer.name}');
            printResults[printer.id] = false;
            failCount++;
            return;
          }

          // 📊 LOG: เริ่มวัดเวลาการพิมพ์แต่ละเครื่อง
          final printerStartTime = DateTime.now();
          debugPrint('🖨️ [Print Time] เริ่มพิมพ์ไปยัง ${printer.name}');
          debugPrint('   ⏰ เริ่มเมื่อ: ${printerStartTime.toString().substring(11, 19)}');

          // พิมพ์ไปยังเครื่องพิมพ์นี้ (isolated try-catch)
          await _printerService.printOrder(
            printer: printer,
            order: order,
            restaurant: _restaurant!,
          );

          // 📊 LOG: วัดเวลาที่ใช้ในการพิมพ์แต่ละเครื่อง
          final printerEndTime = DateTime.now();
          final printerDuration = printerEndTime.difference(printerStartTime);
          final printerDurationSeconds = printerDuration.inMilliseconds / 1000.0;
          debugPrint('✅ [Print Time] พิมพ์เสร็จ: ${printer.name}');
          debugPrint('   ⏰ เสร็จเมื่อ: ${printerEndTime.toString().substring(11, 19)}');
          debugPrint('   ⚡ ใช้เวลา: ${printerDurationSeconds.toStringAsFixed(2)} วินาที');
          if (printerDurationSeconds > 5.0) {
            debugPrint('   ⚠️ ใช้เวลานานเกินไป! (มากกว่า 5 วินาที)');
          } else if (printerDurationSeconds > 3.0) {
            debugPrint('   ⚠️ ใช้เวลาค่อนข้างนาน (มากกว่า 3 วินาที)');
          } else {
            debugPrint('   ✅ เร็วมาก!');
          }

          // สำเร็จ
          printResults[printer.id] = true;
          successCount++;
          debugPrint('✅ [Print] พิมพ์บิลสำเร็จ: ${printer.name} (${printer.id})');
        } catch (e, stackTrace) {
          // Error ในการพิมพ์เครื่องนี้ - ไม่ throw เพื่อให้เครื่องอื่นพิมพ์ต่อได้
          printResults[printer.id] = false;
          failCount++;
          debugPrint('❌ [Print] พิมพ์บิลล้มเหลว ${printer.name} (${printer.id}): $e');
          debugPrint('   Stack trace: $stackTrace');
          
          // ตรวจสอบ error type เพื่อ log ที่ละเอียดขึ้น
          if (e.toString().contains('timeout') || e.toString().contains('connection')) {
            debugPrint('   → เครื่องพิมพ์อาจหลุดการเชื่อมต่อ');
          } else if (e.toString().contains('null')) {
            debugPrint('   → ข้อมูลไม่ครบถ้วน');
          }
        }
      }).toList();

      // รอให้ทุกเครื่องพิมพ์เสร็จ (ใช้ Future.wait แบบไม่ throw error)
      // ใช้ eagerError: false เพื่อไม่ให้ error ของเครื่องหนึ่งทำให้ทั้งหมดล้มเหลว
      await Future.wait(
        printFutures,
        eagerError: false, // สำคัญ: ไม่ throw error แม้บางเครื่องล้มเหลว
      );

      // 📊 LOG: วัดเวลาทั้งหมดที่ใช้ในการพิมพ์
      final printEndTime = DateTime.now();
      final printDuration = printEndTime.difference(printStartTime);
      final printDurationSeconds = printDuration.inMilliseconds / 1000.0;
      debugPrint('🖨️ [Print Time] พิมพ์บิลเสร็จสิ้นทั้งหมด');
      debugPrint('   ⏰ เสร็จเมื่อ: ${printEndTime.toString().substring(11, 19)}');
      debugPrint('   ⚡ ใช้เวลาทั้งหมด: ${printDurationSeconds.toStringAsFixed(2)} วินาที');
      if (printDurationSeconds > 10.0) {
        debugPrint('   ⚠️ ใช้เวลานานเกินไป! (มากกว่า 10 วินาที)');
      } else if (printDurationSeconds > 5.0) {
        debugPrint('   ⚠️ ใช้เวลาค่อนข้างนาน (มากกว่า 5 วินาที)');
      } else {
        debugPrint('   ✅ เร็วมาก!');
      }

      // สรุปผลการพิมพ์
      final totalPrinters = kIsWeb 
        ? _printers.where((p) => p.connectionType != PrinterConnectionType.network).length
        : _printers.length;
      debugPrint(
        '📊 [Print] สรุปการพิมพ์: สำเร็จ $successCount เครื่อง, ล้มเหลว $failCount เครื่อง (ทั้งหมด $totalPrinters เครื่อง)',
      );

      if (successCount > 0) {
        debugPrint('✅ [Print] พิมพ์บิลเสร็จสิ้น - มี $successCount เครื่องพิมพ์สำเร็จ');
      } else {
        debugPrint('⚠️ [Print] ไม่มีเครื่องพิมพ์ใดพิมพ์สำเร็จ');
      }
    } catch (e, stackTrace) {
      // Error ระดับสูงสุด (ไม่ควรเกิดขึ้นเพราะเรา handle error แล้ว)
      debugPrint('❌ [Print] เกิดข้อผิดพลาดระดับสูงสุดในการพิมพ์บิล: $e');
      debugPrint('   Stack trace: $stackTrace');
      // ไม่ throw error - return ผลลัพธ์ที่ได้
    } finally {
      _isBusy = false;
      notifyListeners();
    }

    return printResults; // return ผลลัพธ์การพิมพ์แต่ละเครื่อง
  }

  Future<Uint8List> buildPreviewPdf(
    OrderModel order,
    PrinterDevice printer,
    pdf.PdfPageFormat format,
  ) {
    return _printerService.buildPreview(
      order: order,
      printer: printer,
      format: format,
      restaurant: _restaurant,
    );
  }

  /// Pre-load โลโก้ล่วงหน้าเพื่อให้พิมพ์บิลเร็วขึ้น
  void _preloadLogo(String imageUrl) {
    // ใช้ Future.microtask เพื่อไม่ให้ block UI
    Future.microtask(() async {
      try {
        // ใช้ maxWidth 576 (80mm paper width) เป็นค่าเริ่มต้น
        // Pre-load โลโก้ล่วงหน้าเพื่อให้พิมพ์บิลเร็วขึ้น
        await _templateService.preloadLogo(imageUrl, 576);
        debugPrint('✅ [Preload] โหลดโลโก้ล่วงหน้าเสร็จแล้ว: $imageUrl');
      } catch (e) {
        debugPrint('⚠️ [Preload] เกิดข้อผิดพลาดในการโหลดโลโก้ล่วงหน้า: $e');
        // ไม่ throw error - แค่ log
      }
    });
  }

  @override
  void dispose() {
    _printerSub?.cancel();
    _restaurantSub?.cancel();
    super.dispose();
  }
}

