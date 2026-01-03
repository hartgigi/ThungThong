import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:uuid/uuid.dart';

import '../../../models/printer_model.dart';
import '../../../providers/printer_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../theme/apple_theme.dart';
import '../../../widgets/blur_app_bar.dart';
import '../../../widgets/apple_card.dart';

class PrinterSettingsScreen extends StatelessWidget {
  const PrinterSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final user = authProvider.user;
    final provider = context.watch<PrinterProvider>();

    // ตรวจสอบว่า login แล้วหรือไม่
    if (user == null) {
      return Scaffold(
        backgroundColor: AppleTheme.instagramBackground,
        appBar: BlurAppBar(title: 'ตั้งค่าเครื่องพิมพ์'),
        body: Center(
          child: AppleCard(
            padding: const EdgeInsets.all(AppleTheme.spacingXL),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 64,
                  color: AppleTheme.tertiaryLabel,
                ),
                const SizedBox(height: AppleTheme.spacingM),
                Text(
                  'กรุณาเข้าสู่ระบบก่อน',
                  style: AppleTheme.body.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // ตรวจสอบว่ามี restaurantId หรือไม่
    if (user.restaurantId == null) {
      return Scaffold(
        backgroundColor: AppleTheme.instagramBackground,
        appBar: BlurAppBar(title: 'ตั้งค่าเครื่องพิมพ์'),
        body: Center(
          child: AppleCard(
            padding: const EdgeInsets.all(AppleTheme.spacingXL),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.store_outlined,
                  size: 64,
                  color: AppleTheme.tertiaryLabel,
                ),
                const SizedBox(height: AppleTheme.spacingM),
                Text(
                  'กรุณาตั้งค่าร้านก่อน',
                  style: AppleTheme.body.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppleTheme.instagramBackground,
      appBar: BlurAppBar(
        title: 'ตั้งค่าเครื่องพิมพ์',
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            onPressed: () => _showAddPrinterSheet(context),
            tooltip: 'เพิ่มเครื่องพิมพ์',
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppleTheme.spacingM),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Summary Card
            _SummaryCard(
              total: provider.printers.length,
              limitReached: provider.printers.length >= 5,
            ),
            const SizedBox(height: AppleTheme.spacingM),

            // Scan Block
            _ScanBlock(provider: provider),
            const SizedBox(height: AppleTheme.spacingM),

            // Printers List
            if (provider.printers.isEmpty)
              const _EmptyState()
            else
              ...provider.printers.map(
                (printer) => Padding(
                  padding: const EdgeInsets.only(bottom: AppleTheme.spacingM),
                  child: _PrinterCard(printer: printer),
                ),
              ),

            // Add Button (if not empty)
            if (provider.printers.isNotEmpty && provider.printers.length < 5)
              Padding(
                padding: const EdgeInsets.only(top: AppleTheme.spacingM),
                child: _AddPrinterButton(
                  onPressed: () => _showAddPrinterSheet(context),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddPrinterSheet(BuildContext context) async {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _PrinterFormSheet(),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final int total;
  final bool limitReached;

  const _SummaryCard({required this.total, required this.limitReached});

  @override
  Widget build(BuildContext context) {
    return AppleCard(
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppleTheme.posAccentLight,
              borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            ),
            child: Icon(
              Icons.print_rounded,
              color: AppleTheme.posAccent,
              size: 28,
            ),
          ),
          const SizedBox(width: AppleTheme.spacingM),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'เครื่องพิมพ์ที่เชื่อมต่อ',
                  style: AppleTheme.caption1.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                ),
                const SizedBox(height: AppleTheme.spacingXS),
                Row(
                  children: [
                    Text(
                      '$total',
                      style: AppleTheme.title1.copyWith(
                        color: AppleTheme.posAccent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      ' / 5 เครื่อง',
                      style: AppleTheme.title3.copyWith(
                        color: AppleTheme.label,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                if (limitReached)
                  Padding(
                    padding: const EdgeInsets.only(top: AppleTheme.spacingXS),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 14,
                          color: AppleTheme.systemRed,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'ถึงจำนวนสูงสุดแล้ว',
                          style: AppleTheme.caption1.copyWith(
                            color: AppleTheme.systemRed,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(top: AppleTheme.spacingXS),
                    child: Text(
                      'สามารถเพิ่มได้อีก ${5 - total} เครื่อง',
                      style: AppleTheme.caption1.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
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

class _ScanBlock extends StatelessWidget {
  final PrinterProvider provider;

  const _ScanBlock({required this.provider});

  @override
  Widget build(BuildContext context) {
    return AppleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.search_rounded,
                    color: AppleTheme.posAccent,
                    size: 20,
                  ),
                  const SizedBox(width: AppleTheme.spacingS),
                  Text(
                    'ค้นหาเครื่องพิมพ์ในเครือข่าย',
                    style: AppleTheme.subheadline.copyWith(
                      color: AppleTheme.label,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              TextButton.icon(
                onPressed: provider.isScanning
                    ? null
                    : () => provider.scanNetwork(),
                icon: provider.isScanning
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppleTheme.posAccent,
                        ),
                      )
                    : Icon(
                        Icons.refresh_rounded,
                        size: 18,
                        color: AppleTheme.posAccent,
                      ),
                label: Text(
                  provider.isScanning ? 'กำลังค้นหา...' : 'สแกน',
                  style: AppleTheme.caption1.copyWith(
                    color: AppleTheme.posAccent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (provider.discoveredPrinters.isNotEmpty) ...[
            const SizedBox(height: AppleTheme.spacingM),
            const Divider(),
            const SizedBox(height: AppleTheme.spacingM),
            Text(
              'พบเครื่องพิมพ์',
              style: AppleTheme.caption1.copyWith(
                color: AppleTheme.secondaryLabel,
              ),
            ),
            const SizedBox(height: AppleTheme.spacingS),
            Wrap(
              spacing: AppleTheme.spacingS,
              runSpacing: AppleTheme.spacingS,
              children: provider.discoveredPrinters.map((device) {
                return InkWell(
                  onTap: () => _prefillFromDiscovery(context, device),
                  borderRadius: BorderRadius.circular(AppleTheme.radiusXL),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppleTheme.spacingM,
                      vertical: AppleTheme.spacingS,
                    ),
                    decoration: BoxDecoration(
                      color: AppleTheme.posAccentLight,
                      borderRadius: BorderRadius.circular(AppleTheme.radiusXL),
                      border: Border.all(
                        color: AppleTheme.posAccentMedium.withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.print_rounded,
                          size: 16,
                          color: AppleTheme.posAccent,
                        ),
                        const SizedBox(width: AppleTheme.spacingS),
                        Text(
                          device.name,
                          style: AppleTheme.caption1.copyWith(
                            color: AppleTheme.posAccent,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ] else if (!provider.isScanning) ...[
            const SizedBox(height: AppleTheme.spacingM),
            Row(
              children: [
                Icon(
                  Icons.info_outline_rounded,
                  size: 16,
                  color: AppleTheme.secondaryLabel,
                ),
                const SizedBox(width: AppleTheme.spacingS),
                Text(
                  'ยังไม่พบเครื่องพิมพ์ใหม่ในเครือข่าย',
                  style: AppleTheme.caption1.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  void _prefillFromDiscovery(BuildContext context, DiscoveredPrinter device) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _PrinterFormSheet(
        initialHost: device.address,
        initialPort: device.port,
        initialName: device.name,
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    return AppleCard(
      child: Padding(
        padding: const EdgeInsets.all(AppleTheme.spacingXXL),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppleTheme.posAccentLight,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.print_disabled_rounded,
                size: 40,
                color: AppleTheme.posAccent,
              ),
            ),
            const SizedBox(height: AppleTheme.spacingL),
            Text(
              'ยังไม่มีเครื่องพิมพ์',
              style: AppleTheme.title2.copyWith(
                color: AppleTheme.label,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppleTheme.spacingS),
            Text(
              'เพิ่มเครื่องพิมพ์เพื่อเริ่มใช้งาน',
              style: AppleTheme.subheadline.copyWith(
                color: AppleTheme.secondaryLabel,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

class _PrinterCard extends StatelessWidget {
  final PrinterDevice printer;

  const _PrinterCard({required this.printer});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<PrinterProvider>();
    return AppleCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppleTheme.posAccentLight,
                  borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                ),
                child: Icon(
                  printer.connectionType == PrinterConnectionType.network
                      ? Icons.wifi_rounded
                      : Icons.print_rounded,
                  color: AppleTheme.posAccent,
                  size: 24,
                ),
              ),
              const SizedBox(width: AppleTheme.spacingM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            printer.name,
                            style: AppleTheme.headline.copyWith(
                              color: AppleTheme.label,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (printer.defaultForReceipt)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppleTheme.spacingS,
                              vertical: AppleTheme.spacingXS,
                            ),
                            decoration: BoxDecoration(
                              color: AppleTheme.posAccent,
                              borderRadius: BorderRadius.circular(
                                AppleTheme.radiusS,
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.star_rounded,
                                  size: 12,
                                  color: Colors.white,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  'ค่าเริ่มต้น',
                                  style: AppleTheme.caption1.copyWith(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppleTheme.spacingXS),
                    Text(
                      printer.connectionType == PrinterConnectionType.network
                          ? '${printer.host ?? '-'}:${printer.port ?? 9100}'
                          : 'โหมดระบบ (AirPrint/Mopria)',
                      style: AppleTheme.caption1.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          // Note
          if (printer.note != null && printer.note!.isNotEmpty) ...[
            const SizedBox(height: AppleTheme.spacingM),
            Container(
              padding: const EdgeInsets.all(AppleTheme.spacingS),
              decoration: BoxDecoration(
                color: AppleTheme.tertiarySystemBackground,
                borderRadius: BorderRadius.circular(AppleTheme.radiusS),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.note_outlined,
                    size: 16,
                    color: AppleTheme.secondaryLabel,
                  ),
                  const SizedBox(width: AppleTheme.spacingS),
                  Expanded(
                    child: Text(
                      printer.note!,
                      style: AppleTheme.caption1.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // Actions
          const SizedBox(height: AppleTheme.spacingM),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: provider.isBusy
                      ? null
                      : () => provider.testPrinter(printer),
                  icon: const Icon(Icons.play_circle_outline_rounded, size: 18),
                  label: const Text('ทดสอบ'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppleTheme.posAccent,
                    side: BorderSide(color: AppleTheme.posAccent),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppleTheme.spacingS),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: printer.defaultForReceipt
                      ? null
                      : () => provider.setDefaultReceipt(printer.id),
                  icon: const Icon(Icons.star_outline_rounded, size: 18),
                  label: const Text('ตั้งค่าเริ่มต้น'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppleTheme.posAccent,
                    side: BorderSide(color: AppleTheme.posAccent),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: AppleTheme.spacingS),
              IconButton(
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                      ),
                      title: Text(
                        'ลบเครื่องพิมพ์',
                        style: AppleTheme.headline.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      content: Text(
                        'ยืนยันการลบ ${printer.name} หรือไม่?',
                        style: AppleTheme.body,
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: Text(
                            'ยกเลิก',
                            style: TextStyle(color: AppleTheme.secondaryLabel),
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () => Navigator.pop(context, true),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppleTheme.systemRed,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppleTheme.radiusM,
                              ),
                            ),
                          ),
                          child: const Text('ลบ'),
                        ),
                      ],
                    ),
                  );
                  if (confirmed == true) {
                    try {
                      await provider.deletePrinter(printer.id);
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: const Text('ลบเครื่องพิมพ์สำเร็จ'),
                            backgroundColor: AppleTheme.systemGreen,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppleTheme.radiusM,
                              ),
                            ),
                          ),
                        );
                      }
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              e.toString().replaceAll('Exception: ', ''),
                            ),
                            backgroundColor: AppleTheme.systemRed,
                            behavior: SnackBarBehavior.floating,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppleTheme.radiusM,
                              ),
                            ),
                          ),
                        );
                      }
                    }
                  }
                },
                icon: const Icon(Icons.delete_outline_rounded),
                color: AppleTheme.systemRed,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddPrinterButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _AddPrinterButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: const Icon(Icons.add_rounded),
      label: const Text('เพิ่มเครื่องพิมพ์'),
      style: ElevatedButton.styleFrom(
        backgroundColor: AppleTheme.posAccent,
        foregroundColor: Colors.white,
        padding: const EdgeInsets.symmetric(vertical: AppleTheme.spacingM),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppleTheme.radiusM),
        ),
        elevation: 0,
      ),
    );
  }
}

class _PrinterFormSheet extends StatefulWidget {
  final String? initialHost;
  final int? initialPort;
  final String? initialName;

  const _PrinterFormSheet({
    this.initialHost,
    this.initialPort,
    this.initialName,
  });

  @override
  State<_PrinterFormSheet> createState() => _PrinterFormSheetState();
}

class _PrinterFormSheetState extends State<_PrinterFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _hostCtrl;
  late final TextEditingController _portCtrl;
  late final TextEditingController _noteCtrl;
  PrinterConnectionType _connectionType = PrinterConnectionType.network;
  PrinterPaperSize _paperSize = PrinterPaperSize.mm80;
  bool _autoPrint = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName ?? '');
    _hostCtrl = TextEditingController(text: widget.initialHost ?? '');
    _portCtrl = TextEditingController(
      text: widget.initialPort?.toString() ?? '9100',
    );
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return Container(
      decoration: BoxDecoration(
        color: AppleTheme.instagramWhite,
        borderRadius: const BorderRadius.only(
          topLeft: Radius.circular(AppleTheme.radiusXL),
          topRight: Radius.circular(AppleTheme.radiusXL),
        ),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppleTheme.spacingL),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'เพิ่มเครื่องพิมพ์',
                        style: AppleTheme.title1.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close_rounded),
                      color: AppleTheme.secondaryLabel,
                    ),
                  ],
                ),
                const SizedBox(height: AppleTheme.spacingL),

                // Name
                TextFormField(
                  controller: _nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'ชื่อเครื่องพิมพ์',
                    hintText: 'เช่น เครื่องพิมพ์ร้าน',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppleTheme.spacingM,
                      vertical: AppleTheme.spacingM,
                    ),
                  ),
                  style: AppleTheme.body,
                  validator: (value) => value == null || value.isEmpty
                      ? 'กรุณากรอกชื่อเครื่องพิมพ์'
                      : null,
                ),
                const SizedBox(height: AppleTheme.spacingM),

                // Connection Type
                DropdownButtonFormField<PrinterConnectionType>(
                  value: _connectionType,
                  decoration: InputDecoration(
                    labelText: 'ประเภทการเชื่อมต่อ',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppleTheme.spacingM,
                      vertical: AppleTheme.spacingM,
                    ),
                  ),
                  items: PrinterConnectionType.values.map((type) {
                    return DropdownMenuItem(
                      value: type,
                      child: Text(_translateConnection(type)),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _connectionType = value);
                    }
                  },
                ),
                const SizedBox(height: AppleTheme.spacingM),

                // Network fields
                if (_connectionType == PrinterConnectionType.network) ...[
                  TextFormField(
                    controller: _hostCtrl,
                    decoration: InputDecoration(
                      labelText: 'IP Address',
                      hintText: 'เช่น 192.168.0.10',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppleTheme.spacingM,
                        vertical: AppleTheme.spacingM,
                      ),
                    ),
                    style: AppleTheme.body,
                    validator: (value) => value == null || value.isEmpty
                        ? 'กรุณากรอก IP Address'
                        : null,
                  ),
                  const SizedBox(height: AppleTheme.spacingM),
                  TextFormField(
                    controller: _portCtrl,
                    decoration: InputDecoration(
                      labelText: 'Port',
                      hintText: 'ค่าเริ่มต้น 9100',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: AppleTheme.spacingM,
                        vertical: AppleTheme.spacingM,
                      ),
                    ),
                    style: AppleTheme.body,
                    keyboardType: TextInputType.number,
                    validator: (value) => value == null || value.isEmpty
                        ? 'กรุณากรอก Port'
                        : null,
                  ),
                ] else ...[
                  Container(
                    padding: const EdgeInsets.all(AppleTheme.spacingM),
                    decoration: BoxDecoration(
                      color: AppleTheme.posAccentLight.withOpacity(0.3),
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                      border: Border.all(
                        color: AppleTheme.posAccentLight,
                        width: 1,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          color: AppleTheme.posAccent,
                          size: 20,
                        ),
                        const SizedBox(width: AppleTheme.spacingS),
                        Expanded(
                          child: Text(
                            'โหมดนี้จะใช้ตัวเลือกการพิมพ์ของระบบ (AirPrint / Mopria) '
                            'เมื่อกดพิมพ์จะมี pop-up ให้เลือกเครื่องพิมพ์เอง',
                            style: AppleTheme.caption1.copyWith(
                              color: AppleTheme.posAccentDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppleTheme.spacingM),

                // Paper Size
                DropdownButtonFormField<PrinterPaperSize>(
                  value: _paperSize,
                  decoration: InputDecoration(
                    labelText: 'ขนาดกระดาษ',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppleTheme.spacingM,
                      vertical: AppleTheme.spacingM,
                    ),
                  ),
                  items: PrinterPaperSize.values.map((size) {
                    return DropdownMenuItem(
                      value: size,
                      child: Text(size.displayName),
                    );
                  }).toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setState(() => _paperSize = value);
                    }
                  },
                ),
                const SizedBox(height: AppleTheme.spacingM),

                // Note
                TextFormField(
                  controller: _noteCtrl,
                  decoration: InputDecoration(
                    labelText: 'หมายเหตุ (ไม่บังคับ)',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: AppleTheme.spacingM,
                      vertical: AppleTheme.spacingM,
                    ),
                  ),
                  style: AppleTheme.body,
                  maxLines: 2,
                ),
                const SizedBox(height: AppleTheme.spacingM),

                // Auto Print
                Container(
                  decoration: BoxDecoration(
                    color: AppleTheme.tertiarySystemBackground,
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                  child: SwitchListTile(
                    title: Text(
                      'พิมพ์อัตโนมัติ',
                      style: AppleTheme.subheadline.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'พิมพ์อัตโนมัติทุกครั้งที่มีออเดอร์ใหม่',
                      style: AppleTheme.caption1.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                    value: _autoPrint,
                    onChanged: (value) => setState(() => _autoPrint = value),
                    activeColor: AppleTheme.posAccent,
                  ),
                ),
                const SizedBox(height: AppleTheme.spacingL),

                // Submit Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => _submit(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppleTheme.posAccent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: AppleTheme.spacingM,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      'บันทึก',
                      style: AppleTheme.subheadline.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: MediaQuery.of(context).padding.bottom),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _submit(BuildContext context) async {
    if (!_formKey.currentState!.validate()) return;
    final provider = context.read<PrinterProvider>();
    const uuid = Uuid();

    final device = PrinterDevice(
      id: uuid.v4(),
      name: _nameCtrl.text.trim(),
      connectionType: _connectionType,
      host: _connectionType == PrinterConnectionType.network
          ? _hostCtrl.text.trim()
          : null,
      port: _connectionType == PrinterConnectionType.network
          ? int.tryParse(_portCtrl.text.trim())
          : null,
      note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
      autoPrint: _autoPrint,
      paperSize: _paperSize,
    );

    try {
      await provider.addPrinter(device);
      if (context.mounted) Navigator.pop(context);
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceAll('Exception: ', '')),
            backgroundColor: AppleTheme.systemRed,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            ),
          ),
        );
      }
    }
  }

  String _translateConnection(PrinterConnectionType type) {
    switch (type) {
      case PrinterConnectionType.network:
        return 'เครือข่าย (IP)';
      case PrinterConnectionType.airPrint:
        return 'โหมดระบบ (AirPrint / Mopria)';
      case PrinterConnectionType.bluetooth:
        return 'บลูทูธ (กำลังพัฒนา)';
      case PrinterConnectionType.cloud:
        return 'คลาวด์ (กำลังพัฒนา)';
    }
  }
}
