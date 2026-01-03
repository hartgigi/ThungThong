import 'package:cloud_firestore/cloud_firestore.dart';

enum PrinterConnectionType {
  network,
  airPrint,
  bluetooth,
  cloud,
}

enum PrinterPaperSize {
  mm58, // 58mm thermal (48mm printable)
  mm80, // 80mm thermal (72mm printable)
  a5, // A5 (148 x 210 mm)
  a4, // A4 (210 x 297 mm)
  custom, // Custom size
}

extension PrinterPaperSizeExtension on PrinterPaperSize {
  String get displayName {
    switch (this) {
      case PrinterPaperSize.mm58:
        return '58mm (กระดาษเล็ก)';
      case PrinterPaperSize.mm80:
        return '80mm (กระดาษมาตรฐาน)';
      case PrinterPaperSize.a5:
        return 'A5 (148 x 210 mm)';
      case PrinterPaperSize.a4:
        return 'A4 (210 x 297 mm)';
      case PrinterPaperSize.custom:
        return 'กำหนดเอง';
    }
  }

  // ความกว้างที่พิมพ์ได้จริง (mm)
  double get printableWidth {
    switch (this) {
      case PrinterPaperSize.mm58:
        return 48.0; // 58mm paper, 48mm printable
      case PrinterPaperSize.mm80:
        return 72.0; // 80mm paper, 72mm printable
      case PrinterPaperSize.a5:
        return 148.0;
      case PrinterPaperSize.a4:
        return 210.0;
      case PrinterPaperSize.custom:
        return 72.0; // Default to 80mm
    }
  }

  // ความกว้างกระดาษทั้งหมด (mm)
  double get paperWidth {
    switch (this) {
      case PrinterPaperSize.mm58:
        return 58.0;
      case PrinterPaperSize.mm80:
        return 80.0;
      case PrinterPaperSize.a5:
        return 148.0;
      case PrinterPaperSize.a4:
        return 210.0;
      case PrinterPaperSize.custom:
        return 80.0; // Default
    }
  }
}

class PrinterDevice {
  final String id;
  final String name;
  final PrinterConnectionType connectionType;
  final String? host; // IP/hostname for network printers
  final int? port;
  final String? note;
  final String? macAddress;
  final bool autoPrint;
  final bool defaultForReceipt;
  final bool defaultForKitchen;
  final PrinterPaperSize paperSize;
  final DateTime createdAt;

  PrinterDevice({
    required this.id,
    required this.name,
    required this.connectionType,
    this.host,
    this.port,
    this.note,
    this.macAddress,
    this.autoPrint = false,
    this.defaultForReceipt = false,
    this.defaultForKitchen = false,
    this.paperSize = PrinterPaperSize.mm80,
    DateTime? createdAt,
  }) : createdAt = createdAt ?? DateTime.now();

  PrinterDevice copyWith({
    String? id,
    String? name,
    PrinterConnectionType? connectionType,
    String? host,
    int? port,
    String? note,
    String? macAddress,
    bool? autoPrint,
    bool? defaultForReceipt,
    bool? defaultForKitchen,
    PrinterPaperSize? paperSize,
    DateTime? createdAt,
  }) {
    return PrinterDevice(
      id: id ?? this.id,
      name: name ?? this.name,
      connectionType: connectionType ?? this.connectionType,
      host: host ?? this.host,
      port: port ?? this.port,
      note: note ?? this.note,
      macAddress: macAddress ?? this.macAddress,
      autoPrint: autoPrint ?? this.autoPrint,
      defaultForReceipt: defaultForReceipt ?? this.defaultForReceipt,
      defaultForKitchen: defaultForKitchen ?? this.defaultForKitchen,
      paperSize: paperSize ?? this.paperSize,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'connectionType': connectionType.name,
      'host': host,
      'port': port,
      'note': note,
      'macAddress': macAddress,
      'autoPrint': autoPrint,
      'defaultForReceipt': defaultForReceipt,
      'defaultForKitchen': defaultForKitchen,
      'paperSize': paperSize.name,
      'createdAt': Timestamp.fromDate(createdAt),
    };
  }

  factory PrinterDevice.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    return PrinterDevice(
      id: doc.id,
      name: data['name'] as String? ?? 'Printer',
      connectionType: PrinterConnectionType.values.firstWhere(
        (type) => type.name == data['connectionType'],
        orElse: () => PrinterConnectionType.network,
      ),
      host: data['host'] as String?,
      port: (data['port'] as num?)?.toInt(),
      note: data['note'] as String?,
      macAddress: data['macAddress'] as String?,
      autoPrint: data['autoPrint'] as bool? ?? false,
      defaultForReceipt: data['defaultForReceipt'] as bool? ?? false,
      defaultForKitchen: data['defaultForKitchen'] as bool? ?? false,
      paperSize: PrinterPaperSize.values.firstWhere(
        (size) => size.name == data['paperSize'],
        orElse: () => PrinterPaperSize.mm80,
      ),
      createdAt: (data['createdAt'] as Timestamp?)?.toDate(),
    );
  }
}

class DiscoveredPrinter {
  final String name;
  final String address;
  final int port;

  const DiscoveredPrinter({
    required this.name,
    required this.address,
    required this.port,
  });
}

