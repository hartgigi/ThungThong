import 'package:flutter/material.dart';
import 'package:printing/printing.dart';
import 'package:provider/provider.dart';

import '../../models/order_model.dart';
import '../../providers/printer_provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../theme/apple_theme.dart';
import 'printer/printer_settings_screen.dart';

class OrderDetailScreen extends StatefulWidget {
  final OrderModel order;

  const OrderDetailScreen({super.key, required this.order});

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  late OrderModel _currentOrder;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _currentOrder = widget.order;
    _listenToOrderUpdates();
  }

  void _listenToOrderUpdates() {
    DatabaseService().getOrderStream(_currentOrder.id).listen((order) {
      if (order != null && mounted) {
        setState(() {
          _currentOrder = order;
        });
      }
    });
  }

  Future<void> _updateStatus(OrderStatus newStatus) async {
    setState(() {
      _isLoading = true;
    });

    try {
      await DatabaseService().updateOrderStatus(_currentOrder.id, newStatus);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('อัปเดตสถานะเป็น: ${_getStatusText(newStatus)}'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาด: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _requestPayment() async {
    setState(() {
      _isLoading = true;
    });

    try {
      await DatabaseService().requestPayment(_currentOrder.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ส่งการเรียกเก็บเงินไปยังลูกค้าแล้ว'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาด: ${e.toString()}'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  String _getOrderTypeText(OrderType type) {
    switch (type) {
      case OrderType.dineIn:
        return 'ทานที่ร้าน';
      case OrderType.takeaway:
        return 'ซื้อกลับ';
      case OrderType.pickup:
        return 'มารับเอง';
      case OrderType.delivery:
        return 'จัดส่ง';
    }
  }

  String _getStatusText(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'รอยืนยัน';
      case OrderStatus.confirmed:
        return 'ยืนยันแล้ว';
      case OrderStatus.preparing:
        return 'กำลังทำ';
      case OrderStatus.ready:
        return 'พร้อมเสิร์ฟ';
      case OrderStatus.completed:
        return 'เสร็จสิ้น';
      case OrderStatus.paid:
        return 'จ่ายเงินแล้ว';
      case OrderStatus.cancelled:
        return 'ยกเลิก';
    }
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Colors.orange;
      case OrderStatus.confirmed:
        return Colors.blue;
      case OrderStatus.preparing:
        return Colors.purple;
      case OrderStatus.ready:
        return Colors.green;
      case OrderStatus.completed:
        return Colors.grey;
      case OrderStatus.paid:
        return Colors.teal;
      case OrderStatus.cancelled:
        return Colors.red;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('ออเดอร์โต๊ะ ${_currentOrder.tableNumber}'),
      ),
      body: StreamBuilder<OrderModel?>(
        stream: DatabaseService().getOrderStream(_currentOrder.id),
        builder: (context, snapshot) {
          final order = snapshot.data ?? _currentOrder;

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Order Info Card
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'โต๊ะ ${order.tableNumber}',
                              style: const TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: _getStatusColor(order.status),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(
                                _getStatusText(order.status),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 24,
                          runSpacing: 8,
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.people, size: 20),
                                const SizedBox(width: 8),
                                Text('${order.numberOfPeople} คน'),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  order.orderType == OrderType.dineIn
                                      ? Icons.restaurant
                                      : order.orderType == OrderType.takeaway
                                          ? Icons.shopping_bag
                                          : order.orderType == OrderType.pickup
                                              ? Icons.directions_car
                                              : Icons.delivery_dining,
                                  size: 20,
                                ),
                                const SizedBox(width: 8),
                                Text(_getOrderTypeText(order.orderType)),
                              ],
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.access_time, size: 20),
                                const SizedBox(width: 8),
                                Text(_formatTime(order.createdAt)),
                              ],
                            ),
                          ],
                        ),
                        if (order.orderType == OrderType.delivery &&
                            (order.deliveryRecipientPhone != null ||
                                order.deliveryPlaceName != null ||
                                order.deliveryGrillCount != null)) ...[
                          const SizedBox(height: 16),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blue.shade200),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.delivery_dining,
                                        size: 18, color: Colors.blue.shade700),
                                    const SizedBox(width: 8),
                                    Text(
                                      'ข้อมูลการจัดส่ง',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.blue.shade700,
                                      ),
                                    ),
                                  ],
                                ),
                                if (order.deliveryRecipientPhone != null) ...[
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Icon(Icons.phone,
                                          size: 16, color: Colors.grey[700]),
                                      const SizedBox(width: 8),
                                      Text(
                                        'เบอร์โทร: ${order.deliveryRecipientPhone}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if (order.deliveryPlaceName != null) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Icon(Icons.location_on,
                                          size: 16, color: Colors.grey[700]),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'สถานที่: ${order.deliveryPlaceName}',
                                          style: TextStyle(
                                            fontSize: 13,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                                if (order.deliveryGrillCount != null &&
                                    order.deliveryGrillCount! > 0) ...[
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Icon(Icons.local_fire_department,
                                          size: 16, color: Colors.grey[700]),
                                      const SizedBox(width: 8),
                                      Text(
                                        'จำนวนเตากระทะ: ${order.deliveryGrillCount}',
                                        style: TextStyle(
                                          fontSize: 13,
                                          color: Colors.grey[700],
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                // Order Items
                const Text(
                  'รายการอาหาร',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                ...order.items.map((item) {
                  return Card(
                    margin: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      title: Text(item.menuName),
                      subtitle: item.notes != null && item.notes!.isNotEmpty
                          ? Text('หมายเหตุ: ${item.notes}')
                          : null,
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '${item.quantity} x ${item.price.toStringAsFixed(2)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          Text(
                            '${item.subtotal.toStringAsFixed(2)} บาท',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.deepOrange,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
                const SizedBox(height: 16),
                // Total
                Card(
                  color: Colors.deepOrange.withValues(alpha: 0.1 * 255),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'รวมทั้งหมด',
                          style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          '${order.totalPrice.toStringAsFixed(2)} บาท',
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.deepOrange,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                _PrinterActionSection(
                  order: order,
                  onMissingPrinter: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PrinterSettingsScreen(),
                      ),
                    );
                  },
                ),
                const SizedBox(height: 24),
                // Action Buttons
                if (order.status == OrderStatus.pending) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading
                          ? null
                          : () => _updateStatus(OrderStatus.confirmed),
                      icon: const Icon(Icons.check),
                      label: const Text('ยืนยันออเดอร์'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Colors.green,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: _isLoading
                          ? null
                          : () => _updateStatus(OrderStatus.cancelled),
                      icon: const Icon(Icons.cancel),
                      label: const Text('ยกเลิกออเดอร์'),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                    ),
                  ),
                ] else if (order.status == OrderStatus.confirmed) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading
                          ? null
                          : () => _updateStatus(OrderStatus.preparing),
                      icon: const Icon(Icons.restaurant),
                      label: const Text('เริ่มทำอาหาร'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Colors.purple,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ] else if (order.status == OrderStatus.preparing) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading
                          ? null
                          : () => _updateStatus(OrderStatus.ready),
                      icon: const Icon(Icons.check_circle),
                      label: const Text('พร้อมเสิร์ฟ'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Colors.blue,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ] else if (order.status == OrderStatus.ready) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading
                          ? null
                          : () => _updateStatus(OrderStatus.completed),
                      icon: const Icon(Icons.done_all),
                      label: const Text('เสร็จสิ้น'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Colors.grey,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading ? null : _requestPayment,
                      icon: const Icon(Icons.payment),
                      label: const Text('เรียกเก็บเงิน'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ] else if (order.status == OrderStatus.completed) ...[
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isLoading
                          ? null
                          : () => _updateStatus(OrderStatus.paid),
                      icon: const Icon(Icons.payment),
                      label: const Text('ยืนยันการจ่ายเงิน'),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        backgroundColor: Colors.teal,
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  String _formatTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'เมื่อสักครู่';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} นาทีที่แล้ว';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} ชั่วโมงที่แล้ว';
    } else {
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour}:${dateTime.minute.toString().padLeft(2, '0')}';
    }
  }
}

class _PrinterActionSection extends StatelessWidget {
  final OrderModel order;
  final VoidCallback onMissingPrinter;

  const _PrinterActionSection({
    required this.order,
    required this.onMissingPrinter,
  });

  @override
  Widget build(BuildContext context) {
    return Consumer<PrinterProvider>(
      builder: (context, provider, _) {
        final defaultPrinter = provider.defaultReceiptPrinter;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.print, color: Colors.deepOrange),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        provider.printers.isEmpty
                            ? 'ยังไม่ได้เพิ่มเครื่องพิมพ์'
                            : defaultPrinter != null
                                ? 'พิมพ์ด้วย ${defaultPrinter.name}'
                                : 'เลือกเครื่องพิมพ์',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const PrinterSettingsScreen(),
                          ),
                        );
                      },
                      child: const Text('ตั้งค่า'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: provider.isBusy
                        ? null
                        : () => _handlePrint(context, provider, order),
                    icon: provider.isBusy
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.receipt),
                    label: Text(
                      provider.printers.isEmpty
                          ? 'เพิ่มเครื่องพิมพ์'
                          : 'พิมพ์ใบเสร็จ',
                    ),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _showPreview(context, provider),
                  icon: const Icon(Icons.visibility),
                  label: const Text('ดูหน้าตาใบเสร็จ'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handlePrint(
    BuildContext context,
    PrinterProvider provider,
    OrderModel order,
  ) async {
    // ตรวจสอบว่า login แล้วหรือไม่
    final authProvider = context.read<AuthProvider>();
    final user = authProvider.user;
    
    if (user == null || user.restaurantId == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('กรุณาเข้าสู่ระบบก่อนพิมพ์บิล'),
            backgroundColor: AppleTheme.systemRed,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
      return;
    }

    // ตรวจสอบว่ามีเครื่องพิมพ์หรือไม่
    if (provider.printers.isEmpty) {
      onMissingPrinter.call();
      return;
    }

    // ตรวจสอบ order ว่ามีข้อมูลครบหรือไม่
    if (order.id.isEmpty || order.items.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ออเดอร์ไม่สมบูรณ์ ไม่สามารถพิมพ์ได้'),
          ),
        );
      }
      return;
    }

    try {
      // พิมพ์ไปยังทุกเครื่องพิมพ์ที่เชื่อมต่อพร้อมกัน (ป้องกัน error ทุกจุด)
      final results = await provider.printOrderToAllPrinters(order);

      if (context.mounted) {
        final printerCount = provider.printers.length;
        final successCount = results.values.where((success) => success).length;
        final failCount = results.values.where((success) => !success).length;

        // แสดงข้อความตามผลลัพธ์
        String message;
        if (successCount == printerCount) {
          // สำเร็จทั้งหมด
          message = printerCount > 1
              ? 'พิมพ์ใบเสร็จเรียบร้อย ($printerCount เครื่อง)'
              : 'พิมพ์ใบเสร็จเรียบร้อย';
        } else if (successCount > 0) {
          // สำเร็จบางเครื่อง
          message = 'พิมพ์สำเร็จ $successCount เครื่อง';
          if (failCount > 0) {
            message += ' (ล้มเหลว $failCount เครื่อง)';
          }
        } else {
          // ล้มเหลวทั้งหมด
          message = 'ไม่สามารถพิมพ์ได้ (ลองตรวจสอบการเชื่อมต่อเครื่องพิมพ์)';
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(message),
            backgroundColor: successCount > 0 ? Colors.green : Colors.orange,
          ),
        );
      }
    } catch (e, stackTrace) {
      // Error ระดับสูงสุด (ไม่ควรเกิดขึ้นเพราะเรา handle error แล้ว)
      debugPrint('❌ [Print] เกิดข้อผิดพลาดระดับสูงสุด: $e');
      debugPrint('   Stack trace: $stackTrace');

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'เกิดข้อผิดพลาดในการพิมพ์: ${e.toString().replaceAll('Exception: ', '')}',
            ),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Future<void> _showPreview(
    BuildContext context,
    PrinterProvider provider,
  ) async {
    // ใช้ default printer หรือ printer แรกที่มี
    final printer = provider.defaultReceiptPrinter ?? 
        (provider.printers.isNotEmpty ? provider.printers.first : null);
    
    if (printer == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('กรุณาเพิ่มเครื่องพิมพ์ก่อน'),
          ),
        );
      }
      return;
    }

    await showDialog(
      context: context,
      builder: (_) => Dialog(
        child: SizedBox(
          width: 420,
          height: 600,
          child: PdfPreview(
            canChangePageFormat: false,
            canChangeOrientation: false,
            allowPrinting: false,
            allowSharing: false,
            build: (format) => provider.buildPreviewPdf(order, printer, format),
          ),
        ),
      ),
    );
  }
}

