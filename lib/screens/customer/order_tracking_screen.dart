import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import '../../models/table_model.dart';
import '../../models/restaurant_model.dart';
import '../../models/order_model.dart';
import '../../services/database_service.dart';
import '../../services/customer_alert_service.dart';
import '../../services/tts_service.dart';

class OrderTrackingScreen extends StatefulWidget {
  final String orderId;
  final TableModel table;
  final RestaurantModel? restaurant;

  const OrderTrackingScreen({
    super.key,
    required this.orderId,
    required this.table,
    this.restaurant,
  });

  @override
  State<OrderTrackingScreen> createState() => _OrderTrackingScreenState();
}

class _OrderTrackingScreenState extends State<OrderTrackingScreen> {
  OrderStatus? _lastNotifiedStatus;
  bool _audioEnabled = false;

  @override
  void initState() {
    super.initState();
    // On mobile app, enable audio automatically
    if (!kIsWeb) {
      CustomerAlertService.enableAlerts();
      _audioEnabled = true;
      debugPrint('OrderTrackingScreen: Audio enabled for mobile app');
    } else {
      // On web, user must click button once to enable audio (browser autoplay policy)
      _audioEnabled = false;
      debugPrint('OrderTrackingScreen: Web mode - waiting for user to enable audio');
    }
  }

  Future<void> _enableAudio() async {
    if (kIsWeb) {
      try {
        // Prime TTS by speaking a test message (user interaction required)
        await TtsService.speak('เปิดเสียงแจ้งเตือนแล้ว', language: 'th-TH');
        setState(() {
          _audioEnabled = true;
        });
        debugPrint('OrderTrackingScreen: Audio enabled for web');
      } catch (e) {
        debugPrint('OrderTrackingScreen: Failed to enable audio: $e');
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('ไม่สามารถเปิดเสียงได้ กรุณาลองอีกครั้ง'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.restaurant?.name ?? 'สถานะออเดอร์'),
            Text(
              'โต๊ะ ${widget.table.tableNumber}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ),
      ),
      body: StreamBuilder<OrderModel?>(
        stream: DatabaseService().getOrderStream(widget.orderId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Text('เกิดข้อผิดพลาด: ${snapshot.error}'),
            );
          }

          final order = snapshot.data;
          if (order == null) {
            return const Center(child: Text('กำลังค้นหาข้อมูลออเดอร์...'));
          }

          _maybeNotify(order);

          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Show audio enable button only on web and if not enabled yet
                if (kIsWeb && !_audioEnabled)
                  Card(
                    elevation: 2,
                    margin: const EdgeInsets.only(bottom: 20),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: InkWell(
                      onTap: _enableAudio,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.deepOrange.withValues(alpha: 0.1 * 255),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.volume_up,
                                color: Colors.deepOrange,
                                size: 28,
                              ),
                            ),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'เปิดเสียงแจ้งเตือน',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 16,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    'รับการแจ้งเตือนด้วยเสียงเมื่อร้านค้าอัปเดตสถานะ',
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            const Icon(
                              Icons.chevron_right,
                              color: Colors.grey,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'หมายเลขออเดอร์',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 4),
                        SelectableText(order.id),
                        const SizedBox(height: 16),
                        Text(
                          'ยอดรวม',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        Text(
                          '${order.totalPrice.toStringAsFixed(2)} บาท',
                          style: Theme.of(context)
                              .textTheme
                              .headlineSmall
                              ?.copyWith(color: Colors.deepOrange),
                        ),
                        const SizedBox(height: 8),
                        Text('${order.items.length} รายการ • ${order.numberOfPeople} คน'),
                        const SizedBox(height: 8),
                        Text('ประเภทการสั่ง: ${_orderTypeText(order.orderType)}'),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                Text(
                  'สถานะล่าสุด: ${_statusText(order.status)}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                _buildStatusTimeline(order),
                const SizedBox(height: 24),
                Text(
                  'รายการอาหาร',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                ...order.items.map(
                  (item) => Card(
                    child: ListTile(
                      title: Text(item.menuName),
                      subtitle: item.notes?.isNotEmpty == true
                          ? Text('หมายเหตุ: ${item.notes}')
                          : null,
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('${item.quantity} x ${item.price.toStringAsFixed(2)}'),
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
                  ),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: const Icon(Icons.arrow_back),
                  label: const Text('กลับไปที่เมนู'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _maybeNotify(OrderModel order) {
    if (_lastNotifiedStatus == null) {
      _lastNotifiedStatus = order.status;
      return;
    }

    if (_lastNotifiedStatus != order.status) {
      _lastNotifiedStatus = order.status;
      WidgetsBinding.instance.addPostFrameCallback((_) async {
        if (!mounted) return;
        final message = _statusNotification(order.status, order.tableNumber);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(message)),
        );
        
        // Speak automatically if audio is enabled
        if (_audioEnabled) {
          final ttsMessage = _getTtsMessage(order.status);
          debugPrint('OrderTrackingScreen: Status changed to ${order.status}');
          debugPrint('OrderTrackingScreen: Speaking: "$ttsMessage"');
          
          try {
            await TtsService.speak(ttsMessage, language: 'th-TH');
            debugPrint('OrderTrackingScreen: TTS speak completed');
          } catch (e, stackTrace) {
            debugPrint('OrderTrackingScreen: TTS error: $e');
            debugPrint('OrderTrackingScreen: Stack trace: $stackTrace');
          }
        } else {
          debugPrint('OrderTrackingScreen: Audio not enabled, skipping TTS');
        }
      });
    }
  }

  Widget _buildStatusTimeline(OrderModel order) {
    final steps = [
      OrderStatus.pending,
      OrderStatus.confirmed,
      OrderStatus.preparing,
      OrderStatus.ready,
      OrderStatus.completed,
      OrderStatus.paid,
    ];

    return Column(
      children: steps.map((status) {
        final isReached = _isStatusReached(order.status, status);
        return ListTile(
          leading: Icon(
            isReached ? Icons.check_circle : Icons.radio_button_unchecked,
            color: isReached ? _statusColor(status) : Colors.grey,
          ),
          title: Text(_statusText(status)),
          subtitle: Text(_statusDescription(status)),
        );
      }).toList(),
    );
  }

  bool _isStatusReached(OrderStatus current, OrderStatus target) {
    final order = [
      OrderStatus.pending,
      OrderStatus.confirmed,
      OrderStatus.preparing,
      OrderStatus.ready,
      OrderStatus.completed,
      OrderStatus.paid,
    ];
    return order.indexOf(current) >= order.indexOf(target);
  }

  String _orderTypeText(OrderType type) {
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

  String _statusText(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'รอยืนยันจากร้าน';
      case OrderStatus.confirmed:
        return 'ร้านยืนยันแล้ว';
      case OrderStatus.preparing:
        return 'กำลังทำอาหาร';
      case OrderStatus.ready:
        return 'พร้อมเสิร์ฟ/รับแล้ว';
      case OrderStatus.completed:
        return 'เสิร์ฟเรียบร้อย';
      case OrderStatus.paid:
        return 'ชำระเงินเสร็จ';
      case OrderStatus.cancelled:
        return 'ยกเลิก';
    }
  }

  String _statusDescription(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'ร้านจะได้รับแจ้งเตือนทันที';
      case OrderStatus.confirmed:
        return 'ร้านรับออเดอร์และกำลังเตรียม';
      case OrderStatus.preparing:
        return 'เชฟกำลังทำอาหารของคุณ';
      case OrderStatus.ready:
        return 'อาหารพร้อมเสิร์ฟหรือให้รับแล้ว';
      case OrderStatus.completed:
        return 'ออเดอร์นี้ถูกเสิร์ฟครบแล้ว';
      case OrderStatus.paid:
        return 'การชำระเงินเสร็จสิ้น';
      case OrderStatus.cancelled:
        return 'ออเดอร์นี้ถูกยกเลิก';
    }
  }

  String _statusNotification(OrderStatus status, String tableNumber) {
    switch (status) {
      case OrderStatus.pending:
        return 'ระบบได้รับออเดอร์จากโต๊ะ $tableNumber แล้ว';
      case OrderStatus.confirmed:
        return 'ร้านยืนยันออเดอร์ของคุณแล้ว';
      case OrderStatus.preparing:
        return 'ร้านเริ่มทำอาหารให้คุณแล้ว';
      case OrderStatus.ready:
        return 'อาหารของคุณพร้อมแล้ว กรุณาติดต่อพนักงาน';
      case OrderStatus.completed:
        return 'ออเดอร์เสิร์ฟครบแล้ว';
      case OrderStatus.paid:
        return 'ร้านบันทึกการชำระเงินเรียบร้อย ขอบคุณค่ะ';
      case OrderStatus.cancelled:
        return 'ออเดอร์นี้ถูกยกเลิก กรุณาติดต่อร้าน';
    }
  }

  String _getTtsMessage(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'รอยืนยันจากร้านค้า';
      case OrderStatus.confirmed:
        return 'ร้านค้ายืนยันแล้ว';
      case OrderStatus.preparing:
        return 'กำลังทำอาหาร';
      case OrderStatus.ready:
        return 'พร้อมเสิร์ฟแล้ว';
      case OrderStatus.completed:
        return 'เสิร์ฟเรียบร้อยแล้ว';
      case OrderStatus.paid:
        return 'ชำระเงินสำเร็จ';
      case OrderStatus.cancelled:
        return 'ออเดอร์ถูกยกเลิก';
    }
  }

  Color _statusColor(OrderStatus status) {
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
}

