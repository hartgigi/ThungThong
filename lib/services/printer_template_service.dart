import 'dart:io';
import 'dart:math' as math;

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:image/image.dart' as img;
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart' as pdf;
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/order_model.dart';
import '../models/printer_model.dart';
import '../models/restaurant_model.dart';

/// ระบบพิมพ์ใบเสร็จแบบ Loyvers POS
/// Canvas → Bitmap → ESC/POS Raster Mode
/// ใช้ PDF เป็น Canvas representation แล้วแปลงเป็น Bitmap
class PrinterTemplateService {
  // Singleton pattern เพื่อให้ cache ทำงานได้
  static final PrinterTemplateService _instance = PrinterTemplateService._internal();
  factory PrinterTemplateService() => _instance;
  PrinterTemplateService._internal();
  
  final DateFormat _dateFormat = DateFormat('dd/MM/yyyy HH:mm:ss');
  pw.Font? _thaiFont;
  pw.Font? _thaiBoldFont;
  
  // Cache สำหรับโลโก้ (โหลดครั้งเดียวแล้วเก็บไว้) - ใช้ static เพื่อให้ cache อยู่ตลอด
  static final Map<String, pw.MemoryImage?> _logoCache = {};
  static final Map<String, DateTime> _logoCacheTime = {};
  static const Duration _logoCacheExpiry = Duration(hours: 24); // Cache 24 ชั่วโมง
  
  // Cache สำหรับ CapabilityProfile (โหลดครั้งเดียวแล้วเก็บไว้)
  static CapabilityProfile? _cachedProfile;

  Future<void> _ensureThaiFontsLoaded() async {
    if (_thaiFont != null && _thaiBoldFont != null) return;
    final regularData = await rootBundle.load(
      'assets/fonts/Sarabun-Regular.ttf',
    );
    final boldData = await rootBundle.load('assets/fonts/Sarabun-Bold.ttf');
    _thaiFont = pw.Font.ttf(regularData);
    _thaiBoldFont = pw.Font.ttf(boldData);
  }

  /// Pre-load โลโก้ล่วงหน้า (public method สำหรับ pre-load)
  Future<void> preloadLogo(String imageUrl, int maxWidth) async {
    // เรียก _loadLogo เพื่อโหลดและเก็บใน cache
    await _loadLogo(imageUrl, maxWidth);
  }

  // โหลดโลโก้จาก URL (พร้อม cache)
  Future<pw.MemoryImage?> _loadLogo(String? imageUrl, int maxWidth) async {
    if (imageUrl == null || imageUrl.isEmpty) return null;

    try {
      // ตรวจสอบ cache ก่อน (ใช้ static cache เพื่อให้อยู่ตลอด)
      final cacheKey = '$imageUrl-$maxWidth';
      debugPrint('🖼️ [Logo Load] ตรวจสอบ cache สำหรับ: $cacheKey');
      debugPrint('   📦 Cache size: ${_logoCache.length} items');
      
      if (_logoCache.containsKey(cacheKey)) {
        final cacheTime = _logoCacheTime[cacheKey];
        if (cacheTime != null) {
          final age = DateTime.now().difference(cacheTime);
          if (age < _logoCacheExpiry) {
            debugPrint('🖼️ [Logo Load] ✅ ใช้โลโก้จาก cache (อายุ ${age.inMinutes} นาที) - เร็วมาก!');
            return _logoCache[cacheKey];
          } else {
            debugPrint('🖼️ [Logo Load] ⚠️ Cache หมดอายุแล้ว (อายุ ${age.inHours.toStringAsFixed(1)} ชั่วโมง) - โหลดใหม่');
            _logoCache.remove(cacheKey);
            _logoCacheTime.remove(cacheKey);
          }
        }
      } else {
        debugPrint('🖼️ [Logo Load] ⚠️ ไม่พบใน cache - จะโหลดใหม่');
      }

      // 📊 LOG: เริ่มวัดเวลาการโหลดโลโก้
      final logoStartTime = DateTime.now();
      debugPrint('🖼️ [Logo Load] เริ่มโหลดโลโก้จาก: $imageUrl');
      
      final client = HttpClient();
      final uri = Uri.parse(imageUrl);
      final request = await client.getUrl(uri);
      final response = await request.close();

      if (response.statusCode != 200) return null;

      final bytes = await response.expand((chunk) => chunk).toList();
      final imageBytes = Uint8List.fromList(bytes);
      
      final downloadTime = DateTime.now().difference(logoStartTime);
      debugPrint('   ✅ ดาวน์โหลดเสร็จ: ใช้เวลา ${(downloadTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที (${imageBytes.length} bytes)');

      // แปลงเป็น img.Image เพื่อ resize
      final decodeStartTime = DateTime.now();
      final decodedImage = img.decodeImage(imageBytes);
      if (decodedImage == null) return null;
      final decodeTime = DateTime.now().difference(decodeStartTime);
      debugPrint('   ✅ Decode เสร็จ: ใช้เวลา ${(decodeTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที (${decodedImage.width}x${decodedImage.height})');

      // ⚠️ OPTIMIZATION: Resize ก่อนประมวลผลเพื่อลดจำนวน pixel ที่ต้องประมวลผล
      // Resize ให้พอดีกับความกว้างของใบเสร็จก่อน (ลดขนาดก่อนประมวลผล)
      final logoHeight = 200.0;
      final aspectRatio = decodedImage.height / decodedImage.width;
      final logoWidth = (logoHeight / aspectRatio).clamp(80.0, maxWidth * 0.9);
      
      final resizeStartTime = DateTime.now();
      var resizedImage = img.copyResize(
        decodedImage,
        width: logoWidth.toInt(),
        height: logoHeight.toInt(),
        interpolation: img.Interpolation.linear,
      );
      final resizeTime = DateTime.now().difference(resizeStartTime);
      debugPrint('   ✅ Resize เสร็จ: ใช้เวลา ${(resizeTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที (${resizedImage.width}x${resizedImage.height})');

      // เพิ่ม contrast และ brightness เพื่อให้โลโก้ชัดเจนขึ้น
      // ⚠️ OPTIMIZATION: เนื่องจาก resize ก่อนแล้ว จำนวน pixel น้อยลงมาก ทำให้ loop เร็วขึ้น
      final enhanceStartTime = DateTime.now();
      final pixelCount = resizedImage.width * resizedImage.height;
      debugPrint('   🔄 เริ่ม Enhance: $pixelCount pixels');

      // ปรับ contrast และ brightness (ลด contrast จาก 5.0 เป็น 2.5 เพื่อความเร็ว)
      for (int y = 0; y < resizedImage.height; y++) {
        for (int x = 0; x < resizedImage.width; x++) {
          final pixel = resizedImage.getPixel(x, y);
          final r = pixel.r.toInt();
          final g = pixel.g.toInt();
          final b = pixel.b.toInt();

          // เพิ่ม contrast (ลดจาก 5.0 เป็น 2.5 เพื่อความเร็ว)
          double newR = ((r - 128) * 2.5 + 128).clamp(0, 255).toDouble();
          double newG = ((g - 128) * 2.5 + 128).clamp(0, 255).toDouble();
          double newB = ((b - 128) * 2.5 + 128).clamp(0, 255).toDouble();

          // เพิ่ม brightness (ลดจาก 1.5 เป็น 1.3 เพื่อความเร็ว)
          newR = (newR * 1.3).clamp(0, 255);
          newG = (newG * 1.3).clamp(0, 255);
          newB = (newB * 1.3).clamp(0, 255);

          resizedImage.setPixel(
            x,
            y,
            img.ColorRgb8(
              newR.round().clamp(0, 255).toInt(),
              newG.round().clamp(0, 255).toInt(),
              newB.round().clamp(0, 255).toInt(),
            ),
          );
        }
      }
      final enhanceTime = DateTime.now().difference(enhanceStartTime);
      debugPrint('   ✅ Enhance เสร็จ: ใช้เวลา ${(enhanceTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

      // แปลงเป็น grayscale และทำ threshold เพื่อให้คมชัดสำหรับ thermal printer
      final grayscaleStartTime = DateTime.now();
      resizedImage = img.grayscale(resizedImage);
      final grayscaleTime = DateTime.now().difference(grayscaleStartTime);
      debugPrint('   ✅ Grayscale เสร็จ: ใช้เวลา ${(grayscaleTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

      // ทำ threshold เพื่อให้มีเพียงสีดำและขาว (คมชัดสำหรับ thermal printer)
      final thresholdStartTime = DateTime.now();
      for (int y = 0; y < resizedImage.height; y++) {
        for (int x = 0; x < resizedImage.width; x++) {
          final pixel = resizedImage.getPixel(x, y);
          final brightness = (pixel.r + pixel.g + pixel.b) / 3;
          final value = brightness < 120 ? 0 : 255;
          resizedImage.setPixel(x, y, img.ColorRgb8(value, value, value));
        }
      }
      final thresholdTime = DateTime.now().difference(thresholdStartTime);
      debugPrint('   ✅ Threshold เสร็จ: ใช้เวลา ${(thresholdTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');
      
      final totalLogoTime = DateTime.now().difference(logoStartTime);
      debugPrint('🖼️ [Logo Load] โหลดโลโก้เสร็จสิ้น: ใช้เวลาทั้งหมด ${(totalLogoTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

      // แปลงกลับเป็น bytes
      final encodeStartTime = DateTime.now();
      final resizedBytes = img.encodePng(resizedImage);
      final encodeTime = DateTime.now().difference(encodeStartTime);
      debugPrint('   ✅ Encode PNG: ใช้เวลา ${(encodeTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

      client.close();
      
      final logoImage = pw.MemoryImage(resizedBytes);
      
      // ⚠️ สำคัญ: เก็บใน cache หลังจากโหลดเสร็จแล้ว!
      _logoCache[cacheKey] = logoImage;
      _logoCacheTime[cacheKey] = DateTime.now();
      debugPrint('   💾 เก็บโลโก้ใน cache แล้ว (key: $cacheKey)');
      debugPrint('   📦 Cache size ตอนนี้: ${_logoCache.length} items');
      
      return logoImage;
    } catch (e) {
      // ถ้าโหลดไม่ได้ไม่แสดงโลโก้
      return null;
    }
  }

  // ===== กำหนดขนาดกระดาษ =====

  // ความกว้าง PDF (ใช้สำหรับสร้าง PDF)
  int _getPaperWidth(PrinterPaperSize paperSize) {
    switch (paperSize) {
      case PrinterPaperSize.mm58:
        return 384; // 58mm @ 203 DPI
      case PrinterPaperSize.mm80:
        return 576; // 80mm @ 203 DPI
      case PrinterPaperSize.a5:
        return 1190;
      case PrinterPaperSize.a4:
        return 1654;
      case PrinterPaperSize.custom:
        return 576; // Default 80mm @ 203 DPI
    }
  }

  double _getFontSize(PrinterPaperSize paperSize, {required bool isTitle}) {
    switch (paperSize) {
      case PrinterPaperSize.mm58:
        // Loyvers POS style: ฟอนต์ใหญ่มากจริงๆ
        return isTitle ? 30.0 : 24.0;
      case PrinterPaperSize.mm80:
        // Loyvers POS style: ฟอนต์ใหญ่มากมากจริงๆ
        return isTitle ? 36.0 : 28.0;
      default:
        return isTitle ? 36.0 : 28.0;
    }
  }

  // ===== คำนวณความสูงจากเนื้อหา =====

  ReceiptDimensions _calculateDimensions({
    required OrderModel order,
    required PrinterDevice printer,
    RestaurantModel? restaurant,
    bool isTest = false,
  }) {
    final width = _getPaperWidth(printer.paperSize);
    final baseFontSize = _getFontSize(printer.paperSize, isTitle: false);
    final titleFontSize = _getFontSize(printer.paperSize, isTitle: true);
    // เพิ่ม line height ให้มากขึ้นเพื่อไม่ให้เนื้อหาชิดกันเกินไป
    final lineHeight = baseFontSize * 1.6;
    final titleLineHeight = titleFontSize * 1.6;

    double height = 0;
    final padding = 20.0; // padding สำหรับด้านล่าง

    // ตรวจสอบว่ามีโลโก้หรือไม่
    final hasLogo =
        restaurant?.imageUrl != null && restaurant!.imageUrl!.isNotEmpty;

    // Top padding - ลดลงมากๆเมื่อมีโลโก้
    if (hasLogo) {
      height += 0; // ไม่มี top padding เมื่อมีโลโก้
    } else {
      height += padding; // ใช้ padding ปกติเมื่อไม่มีโลโก้
    }

    // โลโก้ร้าน (ถ้ามี)
    if (hasLogo) {
      height += 200; // เพิ่มความสูงโลโก้เป็น 200px
      height +=
          30; // เพิ่ม spacing หลังโลโก้เป็น 30px เพื่อไม่ให้ติดกับชื่อร้าน
    }

    // ชื่อร้าน
    height += titleLineHeight;
    height += 5;

    // คำอธิบายร้าน
    if (restaurant?.description != null &&
        restaurant!.description!.isNotEmpty) {
      height += lineHeight;
      height += 5;
    }

    // เส้นคั่น
    height += 2;
    height += 5;

    // โต๊ะ + วันที่
    height += lineHeight;
    height += 5;

    // ข้อมูลการจัดส่ง (ถ้าเป็น delivery)
    if (order.orderType == OrderType.delivery &&
        (order.deliveryRecipientPhone != null ||
            order.deliveryPlaceName != null ||
            order.deliveryGrillCount != null)) {
      height += lineHeight; // ประเภท: จัดส่ง
      height += 5;
      if (order.deliveryRecipientPhone != null) {
        height += lineHeight; // เบอร์โทร
        height += 3;
      }
      if (order.deliveryPlaceName != null) {
        height += lineHeight; // สถานที่
        height += 3;
      }
      if (order.deliveryGrillCount != null && order.deliveryGrillCount! > 0) {
        height += lineHeight; // จำนวนเตากระทะ
        height += 3;
      }
    }

    // ข้อมูลชื่อลูกค้า (ถ้าเป็น pickup หรือ takeaway)
    if ((order.orderType == OrderType.pickup ||
            order.orderType == OrderType.takeaway) &&
        order.customerName != null) {
      height += lineHeight; // ประเภท + ชื่อลูกค้า
      height += 5;
    }

    // Test label
    if (isTest) {
      height += lineHeight;
      height += 5;
    }

    // เส้นคั่น
    height += 2;
    height += 5;

    // หัวข้อ "รายการอาหาร"
    height += lineHeight;
    height += 5;

    // เส้นคั่น
    height += 2;
    height += 5;

    // รายการอาหาร
    for (final item in order.items) {
      // ชื่อเมนู
      height += lineHeight;
      height += 4; // เพิ่ม spacing

      // จำนวน x ราคา
      height += lineHeight; // ใช้ lineHeight เต็ม ไม่ใช่ 0.9
      height += 4; // เพิ่ม spacing

      // หมายเหตุ
      if (item.notes != null && item.notes!.isNotEmpty) {
        height += lineHeight * 0.9;
        height += 4; // เพิ่ม spacing
      }
    }

    // เส้นคั่น
    height += 2;
    height += 5;

    // จำนวนรายการทั้งหมด
    height += lineHeight;
    height += 5;

    // เส้นคั่น
    height += 2;
    height += 5;

    // ยอดรวม
    height += titleLineHeight;
    height += 10;

    // ขอบคุณ
    height += lineHeight;
    height += 10; // เพิ่ม spacing หลังขอบคุณ

    // Bottom padding - เพิ่มมากๆ เพื่อไม่ให้ตัดเนื้อหา
    height += padding * 2; // เพิ่มเป็น 2 เท่า

    return ReceiptDimensions(
      width: width,
      height: height.ceil(),
      baseFontSize: baseFontSize,
      titleFontSize: titleFontSize,
      lineHeight: lineHeight,
      titleLineHeight: titleLineHeight,
      padding: padding,
    );
  }

  // ===== สร้าง Canvas (PDF) =====

  Future<Uint8List> _createCanvas({
    required ReceiptDimensions dims,
    required OrderModel order,
    required PrinterDevice printer,
    RestaurantModel? restaurant,
    bool isTest = false,
  }) async {
    final canvasStartTime = DateTime.now();
    debugPrint('   📝 [Canvas] เริ่มสร้าง Canvas (PDF)');
    
    // โหลด font
    final fontStartTime = DateTime.now();
    await _ensureThaiFontsLoaded();
    final fontTime = DateTime.now().difference(fontStartTime);
    if (fontTime.inMilliseconds > 10) {
      debugPrint('   ✅ โหลด Font: ใช้เวลา ${(fontTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');
    }

    // โหลดโลโก้ก่อนสร้าง PDF
    final logoStartTime = DateTime.now();
    pw.MemoryImage? logoImage;
    if (restaurant?.imageUrl != null && restaurant!.imageUrl!.isNotEmpty) {
      logoImage = await _loadLogo(restaurant.imageUrl, dims.width);
    }
    final logoTime = DateTime.now().difference(logoStartTime);
    if (logoTime.inMilliseconds > 10) {
      debugPrint('   ✅ โหลดโลโก้: ใช้เวลา ${(logoTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');
    }

    // สร้าง PDF document
    final docStartTime = DateTime.now();
    final doc = pw.Document(
      theme: pw.ThemeData.withFont(base: _thaiFont!, bold: _thaiBoldFont!),
    );
    final docTime = DateTime.now().difference(docStartTime);
    if (docTime.inMilliseconds > 10) {
      debugPrint('   ✅ สร้าง Document: ใช้เวลา ${(docTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');
    }

    // สร้าง PDF page ที่พอดีกับเนื้อหา (Dynamic Height)
    final pageFormat = pdf.PdfPageFormat(
      dims.width * pdf.PdfPageFormat.point,
      dims.height * pdf.PdfPageFormat.point,
    );

    // Build content และ add page
    final buildContentStartTime = DateTime.now();
    doc.addPage(
      pw.Page(
        pageFormat: pageFormat,
        build: (pw.Context context) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            mainAxisSize: pw.MainAxisSize.min,
            children: _buildReceiptContent(
              order: order,
              printer: printer,
              restaurant: restaurant,
              isTest: isTest,
              dims: dims,
              logoImage: logoImage,
            ),
          );
        },
      ),
    );
    final buildContentTime = DateTime.now().difference(buildContentStartTime);
    debugPrint('   ✅ Build Content: ใช้เวลา ${(buildContentTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

    // Save document
    final saveStartTime = DateTime.now();
    final pdfBytes = doc.save();
    final saveTime = DateTime.now().difference(saveStartTime);
    debugPrint('   ✅ Save PDF: ใช้เวลา ${(saveTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');
    
    final totalCanvasTime = DateTime.now().difference(canvasStartTime);
    debugPrint('   📝 [Canvas] สร้าง Canvas เสร็จ: ใช้เวลาทั้งหมด ${(totalCanvasTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

    return pdfBytes;
  }

  // ===== สร้างเนื้อหาใบเสร็จ =====

  List<pw.Widget> _buildReceiptContent({
    required OrderModel order,
    required PrinterDevice printer,
    RestaurantModel? restaurant,
    required bool isTest,
    required ReceiptDimensions dims,
    pw.MemoryImage? logoImage,
  }) {
    final widgets = <pw.Widget>[];

    // Top padding - ลดลงมากๆเมื่อมีโลโก้
    if (logoImage != null) {
      widgets.add(pw.SizedBox(height: 0)); // ไม่มี top padding เมื่อมีโลโก้
    } else {
      widgets.add(pw.SizedBox(height: dims.padding)); // ใช้ padding ปกติ
    }

    // โลโก้ร้าน (ถ้ามี) - แสดงก่อนชื่อร้าน
    if (logoImage != null) {
      widgets.add(
        pw.Center(
          child: pw.Image(
            logoImage,
            width:
                (dims.width *
                pdf.PdfPageFormat.point *
                0.75), // เพิ่มเป็น 75% ของความกว้างใบเสร็จ
            height:
                200 * pdf.PdfPageFormat.point, // เพิ่มความสูงเป็น 200 points
            fit: pw.BoxFit.contain,
          ),
        ),
      );
      widgets.add(
        pw.SizedBox(height: 30),
      ); // เพิ่ม spacing เป็น 30px เพื่อไม่ให้ติดกับชื่อร้าน
    }

    // ชื่อร้าน
    widgets.add(
      pw.Text(
        restaurant?.name ?? 'Thungthong POS',
        style: pw.TextStyle(
          fontSize: dims.titleFontSize,
          fontWeight: pw.FontWeight.bold,
          font: _thaiBoldFont!,
        ),
        textAlign: pw.TextAlign.center,
      ),
    );
    widgets.add(pw.SizedBox(height: 5));

    // คำอธิบายร้าน
    if (restaurant?.description != null &&
        restaurant!.description!.isNotEmpty) {
      widgets.add(
        pw.Text(
          restaurant.description!,
          style: pw.TextStyle(fontSize: dims.baseFontSize, font: _thaiFont!),
          textAlign: pw.TextAlign.center,
        ),
      );
      widgets.add(pw.SizedBox(height: 5));
    }

    // เส้นคั่น
    widgets.add(pw.Divider(thickness: 1));
    widgets.add(pw.SizedBox(height: 5));

    // โต๊ะ + วันที่
    widgets.add(
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'โต๊ะ ${order.tableNumber}',
            style: pw.TextStyle(
              fontSize: dims.baseFontSize,
              fontWeight: pw.FontWeight.bold,
              font: _thaiBoldFont!,
            ),
          ),
          pw.Text(
            _dateFormat.format(order.createdAt),
            style: pw.TextStyle(fontSize: dims.baseFontSize, font: _thaiFont!),
          ),
        ],
      ),
    );
    widgets.add(pw.SizedBox(height: 5));

    // ข้อมูลการจัดส่ง (ถ้าเป็น delivery)
    if (order.orderType == OrderType.delivery &&
        (order.deliveryRecipientPhone != null ||
            order.deliveryPlaceName != null ||
            order.deliveryGrillCount != null)) {
      widgets.add(
        pw.Container(
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: pdf.PdfColor.fromInt(0xFF000000)),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                'ประเภท: จัดส่ง',
                style: pw.TextStyle(
                  fontSize: dims.baseFontSize,
                  fontWeight: pw.FontWeight.bold,
                  font: _thaiBoldFont!,
                ),
              ),
              if (order.deliveryRecipientPhone != null) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  'เบอร์โทร: ${order.deliveryRecipientPhone}',
                  style: pw.TextStyle(
                    fontSize: dims.baseFontSize,
                    font: _thaiFont!,
                  ),
                ),
              ],
              if (order.deliveryPlaceName != null) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  'สถานที่: ${order.deliveryPlaceName}',
                  style: pw.TextStyle(
                    fontSize: dims.baseFontSize,
                    font: _thaiFont!,
                  ),
                ),
              ],
              if (order.deliveryGrillCount != null &&
                  order.deliveryGrillCount! > 0) ...[
                pw.SizedBox(height: 4),
                pw.Text(
                  'จำนวนเตากระทะ: ${order.deliveryGrillCount}',
                  style: pw.TextStyle(
                    fontSize: dims.baseFontSize,
                    font: _thaiFont!,
                  ),
                ),
              ],
            ],
          ),
        ),
      );
      widgets.add(pw.SizedBox(height: 5));
    }

    // ข้อมูลชื่อลูกค้า (ถ้าเป็น pickup หรือ takeaway)
    if ((order.orderType == OrderType.pickup ||
            order.orderType == OrderType.takeaway) &&
        order.customerName != null) {
      widgets.add(
        pw.Container(
          padding: const pw.EdgeInsets.all(8),
          decoration: pw.BoxDecoration(
            border: pw.Border.all(color: pdf.PdfColor.fromInt(0xFF000000)),
            borderRadius: const pw.BorderRadius.all(pw.Radius.circular(4)),
          ),
          child: pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Text(
                order.orderType == OrderType.pickup
                    ? 'ประเภท: มารับเอง'
                    : 'ประเภท: ซื้อกลับ',
                style: pw.TextStyle(
                  fontSize: dims.baseFontSize,
                  fontWeight: pw.FontWeight.bold,
                  font: _thaiBoldFont!,
                ),
              ),
              pw.SizedBox(height: 4),
              pw.Text(
                'ชื่อลูกค้า: ${order.customerName}',
                style: pw.TextStyle(
                  fontSize: dims.baseFontSize,
                  font: _thaiFont!,
                ),
              ),
            ],
          ),
        ),
      );
      widgets.add(pw.SizedBox(height: 5));
    }

    // Test label
    if (isTest) {
      widgets.add(
        pw.Center(
          child: pw.Text(
            '*** ทดสอบการพิมพ์ ***',
            style: pw.TextStyle(
              fontSize: dims.baseFontSize,
              fontWeight: pw.FontWeight.bold,
              color: pdf.PdfColor.fromInt(0xFFcc3300),
              font: _thaiBoldFont!,
            ),
          ),
        ),
      );
      widgets.add(pw.SizedBox(height: 5));
    }

    // เส้นคั่น
    widgets.add(pw.Divider(thickness: 1));
    widgets.add(pw.SizedBox(height: 5));

    // จำนวนคน
    widgets.add(
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.center,
        children: [
          pw.Text(
            'จำนวนคน: ${order.numberOfPeople}',
            style: pw.TextStyle(
              fontSize: dims.baseFontSize,
              fontWeight: pw.FontWeight.bold,
              font: _thaiBoldFont!,
            ),
          ),
        ],
      ),
    );
    widgets.add(pw.SizedBox(height: 5));

    // หัวข้อ "รายการอาหาร"
    widgets.add(
      pw.Text(
        'รายการอาหาร',
        style: pw.TextStyle(
          fontSize: dims.baseFontSize + 2,
          fontWeight: pw.FontWeight.bold,
          font: _thaiBoldFont!,
        ),
        textAlign: pw.TextAlign.center,
      ),
    );
    widgets.add(pw.SizedBox(height: 5));

    // เส้นคั่น
    widgets.add(pw.Divider(thickness: 1));
    widgets.add(pw.SizedBox(height: 5));

    // รายการอาหาร
    for (final item in order.items) {
      // ชื่อเมนู
      widgets.add(
        pw.Text(
          item.menuName,
          style: pw.TextStyle(
            fontSize: dims.baseFontSize + 1,
            fontWeight: pw.FontWeight.bold,
            font: _thaiBoldFont!,
          ),
        ),
      );
      widgets.add(pw.SizedBox(height: 2));

      // จำนวน x ราคา = ยอดรวม
      widgets.add(
        pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              '${item.quantity} x ${item.price.toStringAsFixed(2)}',
              style: pw.TextStyle(
                fontSize: dims.baseFontSize * 0.9,
                font: _thaiFont!,
              ),
            ),
            pw.Text(
              '${item.subtotal.toStringAsFixed(2)} บาท',
              style: pw.TextStyle(
                fontSize: dims.baseFontSize,
                fontWeight: pw.FontWeight.bold,
                font: _thaiBoldFont!,
              ),
            ),
          ],
        ),
      );
      widgets.add(pw.SizedBox(height: 2));

      // หมายเหตุ
      if (item.notes != null && item.notes!.isNotEmpty) {
        widgets.add(
          pw.Text(
            'หมายเหตุ: ${item.notes}',
            style: pw.TextStyle(
              fontSize: dims.baseFontSize * 0.8,
              fontStyle: pw.FontStyle.italic,
              font: _thaiFont!,
            ),
          ),
        );
        widgets.add(pw.SizedBox(height: 2));
      }
    }

    // เส้นคั่น
    widgets.add(pw.Divider(thickness: 1));
    widgets.add(pw.SizedBox(height: 5));

    // จำนวนรายการทั้งหมด
    final totalItems = order.items.fold<int>(
      0,
      (sum, item) => sum + item.quantity,
    );
    widgets.add(
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'จำนวนรายการทั้งหมด',
            style: pw.TextStyle(fontSize: dims.baseFontSize, font: _thaiFont!),
          ),
          pw.Text(
            '$totalItems รายการ',
            style: pw.TextStyle(fontSize: dims.baseFontSize, font: _thaiFont!),
          ),
        ],
      ),
    );
    widgets.add(pw.SizedBox(height: 5));

    // เส้นคั่น
    widgets.add(pw.Divider(thickness: 1));
    widgets.add(pw.SizedBox(height: 5));

    // ยอดรวม
    widgets.add(
      pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(
            'ยอดรวม',
            style: pw.TextStyle(
              fontSize: dims.titleFontSize,
              fontWeight: pw.FontWeight.bold,
              font: _thaiBoldFont!,
            ),
          ),
          pw.Text(
            '${order.totalPrice.toStringAsFixed(2)} บาท',
            style: pw.TextStyle(
              fontSize: dims.titleFontSize,
              fontWeight: pw.FontWeight.bold,
              color: pdf.PdfColor.fromInt(0xFFcc3300),
              font: _thaiBoldFont!,
            ),
          ),
        ],
      ),
    );
    widgets.add(pw.SizedBox(height: 10));

    // ขอบคุณ
    widgets.add(
      pw.Text(
        'ขอบคุณที่ใช้บริการ',
        style: pw.TextStyle(fontSize: dims.baseFontSize, font: _thaiFont!),
        textAlign: pw.TextAlign.center,
      ),
    );

    // Bottom padding - เพิ่มมากๆ เพื่อไม่ให้ตัดเนื้อหา
    widgets.add(pw.SizedBox(height: dims.padding * 2));

    return widgets;
  }

  // ===== แปลง PDF → Bitmap =====

  Future<img.Image> _pdfToBitmap(Uint8List pdfBytes) async {
    debugPrint('   🖼️ [PDF→Bitmap] เริ่มแปลง PDF → Bitmap');
    
    // ⚡ OPTIMIZATION: ลด DPI จาก 203 เป็น 150 เพื่อความเร็วสูงสุด (คุณภาพยังดีพอสำหรับ thermal printer)
    // 150 DPI = เร็วกว่า 180 DPI มาก แต่คุณภาพยังดีพอสำหรับ thermal printer (ความละเอียดไม่สูงอยู่แล้ว)
    final images = Printing.raster(pdfBytes, pages: [0], dpi: 150);
    debugPrint('   🔄 เริ่ม Raster: ใช้ DPI 150 (ลดจาก 203 เพื่อความเร็วสูงสุด)');

    PdfRaster? raster;
    final awaitStartTime = DateTime.now();
    await for (final pageRaster in images) {
      raster = pageRaster;
      break;
    }
    final awaitTime = DateTime.now().difference(awaitStartTime);
    debugPrint('   ✅ Raster เสร็จ: ใช้เวลา ${(awaitTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

    if (raster == null) {
      throw Exception('ไม่สามารถแปลง PDF เป็นภาพได้');
    }

    final toPngStartTime = DateTime.now();
    final pngBytes = await raster.toPng();
    final toPngTime = DateTime.now().difference(toPngStartTime);
    debugPrint('   ✅ แปลงเป็น PNG: ใช้เวลา ${(toPngTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที (${pngBytes.length} bytes)');
    
    if (pngBytes.isEmpty) {
      throw Exception('ไม่สามารถแปลง PDF เป็นภาพได้: PNG bytes ว่าง');
    }

    final decodeStartTime = DateTime.now();
    final decodedImage = img.decodePng(pngBytes);
    final decodeTime = DateTime.now().difference(decodeStartTime);
    debugPrint('   ✅ Decode PNG: ใช้เวลา ${(decodeTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');
    if (decodedImage == null) {
      throw Exception('ไม่สามารถแปลง PDF เป็นภาพได้: decodePng() return null');
    }

    // ไม่ crop whitespace เพื่อให้เห็นเนื้อหาทั้งหมด
    // return _cropWhitespace(decodedImage);
    return decodedImage;
  }

  // ===== Crop Whitespace แบบแม่นยำ =====
  // ปิดการใช้งานชั่วคราวเพื่อให้เห็นเนื้อหาทั้งหมด

  // ignore: unused_element
  img.Image _cropWhitespace(img.Image image) {
    if (image.width == 0 || image.height == 0) return image;

    // ใช้ threshold 248 เพื่อไม่ให้ตัดเนื้อหา (brightness < 248 = มีเนื้อหา)
    // แต่ยัง crop whitespace ที่เป็นสีขาวแท้ๆ ได้
    const whiteThreshold = 248;

    // หา topY
    int topY = image.height;
    for (int y = 0; y < image.height; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        final brightness = (pixel.r + pixel.g + pixel.b) / 3;
        if (brightness < whiteThreshold) {
          topY = y;
          y = image.height; // break outer loop
          break;
        }
      }
    }

    // หา bottomY
    int bottomY = 0;
    for (int y = image.height - 1; y >= 0; y--) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        final brightness = (pixel.r + pixel.g + pixel.b) / 3;
        if (brightness < whiteThreshold) {
          bottomY = y;
          y = -1; // break outer loop
          break;
        }
      }
    }

    if (topY > bottomY) return image;

    // หา leftX และ rightX
    int leftX = image.width;
    int rightX = 0;
    for (int y = topY; y <= bottomY; y++) {
      for (int x = 0; x < image.width; x++) {
        final pixel = image.getPixel(x, y);
        final brightness = (pixel.r + pixel.g + pixel.b) / 3;
        if (brightness < whiteThreshold) {
          if (x < leftX) leftX = x;
          if (x > rightX) rightX = x;
        }
      }
    }

    if (leftX > rightX) return image;

    // Padding: top/sides/bottom เพิ่ม padding เพื่อไม่ให้ตัดเนื้อหา
    const padding = 10; // เพิ่ม padding เป็น 10px เพื่อให้แน่ใจว่าไม่ตัดเนื้อหา
    final minX = math.max(0, leftX - padding);
    final minY = math.max(0, topY - padding);
    final maxX = math.min(image.width, rightX + padding + 1);
    final maxY = math.min(
      image.height,
      bottomY + padding + 1,
    ); // เพิ่ม padding ด้านล่าง

    final width = maxX - minX;
    final height = maxY - minY;

    if (width <= 0 || height <= 0) return image;

    return img.copyCrop(image, x: minX, y: minY, width: width, height: height);
  }

  // ===== เตรียมภาพสำหรับเครื่องพิมพ์ =====

  img.Image _prepareImage(img.Image image, PrinterDevice printer) {
    debugPrint('   🖼️ [Prepare Image] เริ่มเตรียมภาพ (${image.width}x${image.height})');
    
    // ใช้ความกว้างจริงของเครื่องพิมพ์ (203 DPI)
    final targetWidth = _getPaperWidth(printer.paperSize);

    // แปลงเป็น grayscale
    final grayscaleStartTime = DateTime.now();
    final grayscale = img.grayscale(image);
    final grayscaleTime = DateTime.now().difference(grayscaleStartTime);
    debugPrint('   ✅ Grayscale: ใช้เวลา ${(grayscaleTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

    // Resize ให้พอดีกับความกว้างของเครื่องพิมพ์
    if (grayscale.width != targetWidth) {
      final resizeStartTime = DateTime.now();
      final aspectRatio = grayscale.height / grayscale.width;
      final targetHeight = (targetWidth * aspectRatio).toInt();
      final resized = img.copyResize(
        grayscale,
        width: targetWidth,
        height: targetHeight,
        interpolation: img.Interpolation.linear,
      );
      final resizeTime = DateTime.now().difference(resizeStartTime);
      debugPrint('   ✅ Resize: ใช้เวลา ${(resizeTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที (${resized.width}x${resized.height})');
      return resized;
    }

    return grayscale;
  }

  // ===== สร้างใบเสร็จสำหรับ Network Printer =====

  Future<Uint8List> buildNetworkReceipt({
    required OrderModel order,
    required PrinterDevice printer,
    RestaurantModel? restaurant,
    bool isTest = false,
  }) async {
    try {
      final buildStartTime = DateTime.now();
      debugPrint('📄 [Receipt Build] เริ่มสร้าง receipt (buildNetworkReceipt)');
      
      // 1. คำนวณขนาดจากเนื้อหา
      final calcDimsStartTime = DateTime.now();
      final dims = _calculateDimensions(
        order: order,
        printer: printer,
        restaurant: restaurant,
        isTest: isTest,
      );
      final calcDimsTime = DateTime.now().difference(calcDimsStartTime);
      debugPrint('   ✅ คำนวณขนาด: ใช้เวลา ${(calcDimsTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

      // 2. สร้าง Canvas (PDF)
      final createCanvasStartTime = DateTime.now();
      final pdfBytes = await _createCanvas(
        dims: dims,
        order: order,
        printer: printer,
        restaurant: restaurant,
        isTest: isTest,
      );
      final createCanvasTime = DateTime.now().difference(createCanvasStartTime);
      debugPrint('   ✅ สร้าง Canvas (PDF): ใช้เวลา ${(createCanvasTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที (${pdfBytes.length} bytes)');

      // 3. แปลง PDF → Bitmap
      final pdfToBitmapStartTime = DateTime.now();
      final bitmap = await _pdfToBitmap(pdfBytes);
      final pdfToBitmapTime = DateTime.now().difference(pdfToBitmapStartTime);
      debugPrint('   ✅ แปลง PDF → Bitmap: ใช้เวลา ${(pdfToBitmapTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

      // 4. เตรียมภาพสำหรับเครื่องพิมพ์
      final prepareImageStartTime = DateTime.now();
      final preparedImage = _prepareImage(bitmap, printer);
      final prepareImageTime = DateTime.now().difference(prepareImageStartTime);
      debugPrint('   ✅ เตรียมภาพ: ใช้เวลา ${(prepareImageTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

      // 5. สร้าง ESC/POS commands
      final escPosStartTime = DateTime.now();
      final paperSize = switch (printer.paperSize) {
        PrinterPaperSize.mm58 => PaperSize.mm58,
        PrinterPaperSize.mm80 => PaperSize.mm80,
        _ => PaperSize.mm80,
      };

      // ⚡ OPTIMIZATION: Cache CapabilityProfile เพื่อไม่ต้องโหลดใหม่ทุกครั้ง
      if (_cachedProfile == null) {
        final profileStartTime = DateTime.now();
        _cachedProfile = await CapabilityProfile.load();
        final profileTime = DateTime.now().difference(profileStartTime);
        debugPrint('   ✅ โหลด CapabilityProfile: ใช้เวลา ${(profileTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที (ครั้งแรก)');
      } else {
        debugPrint('   ✅ ใช้ CapabilityProfile จาก cache (เร็วมาก!)');
      }
      final generator = Generator(paperSize, _cachedProfile!);

      final bytes = <int>[];

      // Clear printer buffer หลายครั้งเพื่อไม่ให้มีเนื้อหาเก่า
      bytes.addAll([0x1B, 0x40]); // ESC @ (Initialize printer)
      bytes.addAll(generator.reset());
      bytes.addAll([0x1B, 0x40]); // ESC @ อีกครั้ง
      bytes.addAll([0x0A, 0x0A, 0x0A]); // Feed 3 lines เพื่อ clear buffer

      // ส่งภาพ
      bytes.addAll(generator.image(preparedImage));

      // Feed 3 บรรทัดเพื่อให้เห็นเนื้อหาสุดท้าย
      bytes.addAll(generator.feed(3));

      // Full cut
      bytes.addAll([0x1D, 0x56, 0x00]); // GS V 0 = Full cut
      
      final escPosTime = DateTime.now().difference(escPosStartTime);
      debugPrint('   ✅ สร้าง ESC/POS commands: ใช้เวลา ${(escPosTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');
      
      final totalBuildTime = DateTime.now().difference(buildStartTime);
      debugPrint('📄 [Receipt Build] สร้าง receipt เสร็จ: ใช้เวลาทั้งหมด ${(totalBuildTime.inMilliseconds / 1000.0).toStringAsFixed(2)} วินาที');

      return Uint8List.fromList(bytes);
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการสร้างใบเสร็จ: $e');
    }
  }

  // ===== สร้าง PDF สำหรับ Preview/Non-network Printer =====

  Future<Uint8List> buildPdfReceipt({
    required OrderModel order,
    required PrinterDevice printer,
    RestaurantModel? restaurant,
    bool isTest = false,
    pdf.PdfPageFormat? pageFormat,
  }) async {
    final dims = _calculateDimensions(
      order: order,
      printer: printer,
      restaurant: restaurant,
      isTest: isTest,
    );

    final pdfBytes = await _createCanvas(
      dims: dims,
      order: order,
      printer: printer,
      restaurant: restaurant,
      isTest: isTest,
    );

    return pdfBytes;
  }
}

// ===== Data Classes =====

class ReceiptDimensions {
  final int width;
  final int height;
  final double baseFontSize;
  final double titleFontSize;
  final double lineHeight;
  final double titleLineHeight;
  final double padding;

  ReceiptDimensions({
    required this.width,
    required this.height,
    required this.baseFontSize,
    required this.titleFontSize,
    required this.lineHeight,
    required this.titleLineHeight,
    required this.padding,
  });
}
