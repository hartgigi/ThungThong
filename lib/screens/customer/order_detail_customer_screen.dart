import 'package:flutter/material.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../models/order_model.dart';
import '../../services/database_service.dart';
import '../../models/restaurant_model.dart';

class OrderDetailCustomerScreen extends StatefulWidget {
  final OrderModel order;

  const OrderDetailCustomerScreen({
    super.key,
    required this.order,
  });

  @override
  State<OrderDetailCustomerScreen> createState() =>
      _OrderDetailCustomerScreenState();
}

class _OrderDetailCustomerScreenState
    extends State<OrderDetailCustomerScreen> {
  RestaurantModel? _restaurant;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadRestaurant();
  }

  Future<void> _loadRestaurant() async {
    try {
      final restaurant =
          await DatabaseService().getRestaurant(widget.order.restaurantId);
      setState(() {
        _restaurant = restaurant;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
    }
  }

  Future<void> _requestBill() async {
    try {
      await DatabaseService().requestBill(widget.order.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('เรียกเก็บเงินแล้ว ร้านค้าจะได้รับแจ้งเตือน'),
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
    }
  }

  Future<void> _confirmPayment() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('ยืนยันการจ่ายเงิน'),
        content: const Text('คุณต้องการยืนยันว่าจ่ายเงินแล้วใช่หรือไม่?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('ยกเลิก'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('ยืนยัน'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await DatabaseService().confirmPayment(widget.order.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('ยืนยันการจ่ายเงินแล้ว'),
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
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('รายละเอียดออเดอร์'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Restaurant Info
                  if (_restaurant != null) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          children: [
                            if (_restaurant!.imageUrl != null &&
                                _restaurant!.imageUrl!.isNotEmpty)
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8),
                                child: CachedNetworkImage(
                                  imageUrl: _restaurant!.imageUrl!,
                                  width: 60,
                                  height: 60,
                                  fit: BoxFit.cover,
                                  placeholder: (context, url) => Container(
                                    width: 60,
                                    height: 60,
                                    color: Colors.grey[300],
                                    child: const Center(
                                      child: CircularProgressIndicator(),
                                    ),
                                  ),
                                  errorWidget: (context, url, error) =>
                                      const Icon(Icons.restaurant, size: 40),
                                ),
                              )
                            else
                              const Icon(Icons.restaurant, size: 40),
                            const SizedBox(width: 16),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _restaurant!.name,
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  if (_restaurant!.description != null)
                                    Text(
                                      _restaurant!.description!,
                                      style: TextStyle(
                                        fontSize: 14,
                                        color: Colors.grey[600],
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Order Info
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'ข้อมูลออเดอร์',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          _buildInfoRow('โต๊ะ', 'โต๊ะ ${widget.order.tableNumber}'),
                          _buildInfoRow(
                              'จำนวนคน', '${widget.order.numberOfPeople} คน'),
                          _buildInfoRow(
                            'ประเภทการสั่ง',
                            _getOrderTypeText(widget.order.orderType),
                          ),
                          if (widget.order.orderType == OrderType.delivery &&
                              (widget.order.deliveryRecipientPhone != null ||
                                  widget.order.deliveryPlaceName != null ||
                                  widget.order.deliveryGrillCount != null)) ...[
                            if (widget.order.deliveryRecipientPhone != null)
                              _buildInfoRow(
                                'เบอร์โทรผู้รับ',
                                widget.order.deliveryRecipientPhone!,
                              ),
                            if (widget.order.deliveryPlaceName != null)
                              _buildInfoRow(
                                'สถานที่จัดส่ง',
                                widget.order.deliveryPlaceName!,
                              ),
                            if (widget.order.deliveryGrillCount != null)
                              _buildInfoRow(
                                'จำนวนเตากระทะ',
                                '${widget.order.deliveryGrillCount}',
                              ),
                          ],
                          _buildInfoRow(
                            'สถานะ',
                            _getStatusText(widget.order.status),
                          ),
                          _buildInfoRow(
                            'วันที่สั่ง',
                            _formatDateTime(widget.order.createdAt),
                          ),
                          if (widget.order.confirmedAt != null)
                            _buildInfoRow(
                              'ยืนยันเมื่อ',
                              _formatDateTime(widget.order.confirmedAt!),
                            ),
                          if (widget.order.completedAt != null)
                            _buildInfoRow(
                              'เสร็จเมื่อ',
                              _formatDateTime(widget.order.completedAt!),
                            ),
                          if (widget.order.paidAt != null)
                            _buildInfoRow(
                              'จ่ายเงินเมื่อ',
                              _formatDateTime(widget.order.paidAt!),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Order Items
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'รายการอาหาร',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 16),
                          ...widget.order.items.map((item) => Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.menuName,
                                            style: const TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          if (item.notes != null &&
                                              item.notes!.isNotEmpty)
                                            Padding(
                                              padding:
                                                  const EdgeInsets.only(top: 4),
                                              child: Text(
                                                'หมายเหตุ: ${item.notes}',
                                                style: TextStyle(
                                                  fontSize: 12,
                                                  color: Colors.grey[600],
                                                  fontStyle: FontStyle.italic,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          '${item.quantity} x ${item.price.toStringAsFixed(2)}',
                                          style: TextStyle(
                                            fontSize: 14,
                                            color: Colors.grey[600],
                                          ),
                                        ),
                                        Text(
                                          '${item.subtotal.toStringAsFixed(2)} บาท',
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.deepOrange,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              )),
                        ],
                      ),
                    ),
                  ),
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
                            '${widget.order.totalPrice.toStringAsFixed(2)} บาท',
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

                  // Action Buttons
                  if (widget.order.status == OrderStatus.completed ||
                      widget.order.status == OrderStatus.ready) ...[
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _requestBill,
                        icon: const Icon(Icons.request_quote),
                        label: const Text('เรียกเก็บเงิน'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: Colors.blue,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (widget.order.status == OrderStatus.ready) ...[
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: _confirmPayment,
                        icon: const Icon(Icons.payment),
                        label: const Text('ยืนยันการจ่ายเงิน'),
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          backgroundColor: Colors.green,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
    );
  }

  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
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

  String _formatDateTime(DateTime dateTime) {
    return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour.toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(2, '0')}';
  }
}

