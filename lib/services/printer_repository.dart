import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../models/printer_model.dart';

class PrinterRepository {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _printerCollection(
    String restaurantId,
  ) {
    return _firestore
        .collection('restaurants')
        .doc(restaurantId)
        .collection('printers');
  }

  Stream<List<PrinterDevice>> streamPrinters(String restaurantId) {
    return _printerCollection(restaurantId)
        .orderBy('createdAt', descending: false)
        .snapshots()
        .map(
          (snapshot) =>
              snapshot.docs.map(PrinterDevice.fromDoc).toList(growable: false),
        )
        .handleError((error) {
          if (error is FirebaseException && error.code == 'permission-denied') {
            debugPrint('Permission denied when streaming printers: ${error.message}');
          }
          debugPrint('Error streaming printers: $error');
          return <PrinterDevice>[];
        });
  }

  Future<void> addPrinter(String restaurantId, PrinterDevice printer) async {
    try {
      await _printerCollection(restaurantId)
          .doc(printer.id)
          .set(printer.toMap());
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception('ไม่มีสิทธิ์เพิ่มเครื่องพิมพ์ กรุณาตรวจสอบว่าได้ login แล้วและเป็นเจ้าของร้าน');
      }
      debugPrint('Error adding printer: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('Unexpected error adding printer: $e');
      rethrow;
    }
  }

  Future<void> updatePrinter(
    String restaurantId,
    PrinterDevice printer,
  ) async {
    try {
      await _printerCollection(restaurantId)
          .doc(printer.id)
          .update(printer.toMap());
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception('ไม่มีสิทธิ์แก้ไขเครื่องพิมพ์ กรุณาตรวจสอบว่าได้ login แล้วและเป็นเจ้าของร้าน');
      }
      debugPrint('Error updating printer: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('Unexpected error updating printer: $e');
      rethrow;
    }
  }

  Future<void> deletePrinter(String restaurantId, String printerId) async {
    try {
      await _printerCollection(restaurantId).doc(printerId).delete();
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') {
        throw Exception('ไม่มีสิทธิ์ลบเครื่องพิมพ์ กรุณาตรวจสอบว่าได้ login แล้วและเป็นเจ้าของร้าน');
      }
      debugPrint('Error deleting printer: ${e.code} - ${e.message}');
      rethrow;
    } catch (e) {
      debugPrint('Unexpected error deleting printer: $e');
      rethrow;
    }
  }

  Future<void> clearDefaults(
    String restaurantId, {
    required bool receipt,
  }) async {
    final query = await _printerCollection(restaurantId).get();
    for (final doc in query.docs) {
      final data = doc.data();
      if (receipt && data['defaultForReceipt'] == true ||
          (!receipt && data['defaultForKitchen'] == true)) {
        await doc.reference.update({
          receipt ? 'defaultForReceipt' : 'defaultForKitchen': false,
        });
      }
    }
  }
}

