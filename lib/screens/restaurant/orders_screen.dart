import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../models/order_model.dart';
import '../../services/database_service.dart';
import '../../providers/auth_provider.dart';
import '../../theme/apple_theme.dart';
import '../../widgets/blur_app_bar.dart';
import '../../widgets/apple_card.dart';
import 'order_detail_screen.dart';
import 'printer/printer_settings_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  String _selectedFilter = 'all'; // pending, all, history

  // Memoization cache for filtered orders
  List<OrderModel>? _lastOrders;
  String? _lastFilter;
  List<OrderModel>? _cachedFilteredOrders;

  // Cache for formatted dates
  final Map<DateTime, String> _dateFormatCache = {};

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;

    if (user?.restaurantId == null) {
      return Scaffold(
        backgroundColor: AppleTheme.instagramBackground,
        appBar: BlurAppBar(title: 'ออเดอร์'),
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
        title: 'ออเดอร์',
        actions: [
          IconButton(
            icon: const Icon(Icons.print_outlined),
            tooltip: 'ตั้งค่าเครื่องพิมพ์',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const PrinterSettingsScreen(),
                ),
              );
            },
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.filter_list_rounded),
            onSelected: (value) {
              setState(() {
                _selectedFilter = value;
                _cachedFilteredOrders = null; // Invalidate cache
              });
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                value: 'pending',
                child: Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 20,
                      color: _selectedFilter == 'pending'
                          ? AppleTheme.posAccent
                          : AppleTheme.secondaryLabel,
                    ),
                    const SizedBox(width: AppleTheme.spacingS),
                    const Text('รอยืนยัน'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'all',
                child: Row(
                  children: [
                    Icon(
                      Icons.list_rounded,
                      size: 20,
                      color: _selectedFilter == 'all'
                          ? AppleTheme.posAccent
                          : AppleTheme.secondaryLabel,
                    ),
                    const SizedBox(width: AppleTheme.spacingS),
                    const Text('ทั้งหมด'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'history',
                child: Row(
                  children: [
                    Icon(
                      Icons.history_rounded,
                      size: 20,
                      color: _selectedFilter == 'history'
                          ? AppleTheme.posAccent
                          : AppleTheme.secondaryLabel,
                    ),
                    const SizedBox(width: AppleTheme.spacingS),
                    const Text('ประวัติทั้งหมด'),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: StreamBuilder<List<OrderModel>>(
        stream: _selectedFilter == 'pending'
            ? DatabaseService().getPendingOrdersByRestaurant(
                user!.restaurantId!,
              )
            : DatabaseService().getOrdersByRestaurant(user!.restaurantId!),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: AppleCard(
                padding: const EdgeInsets.all(AppleTheme.spacingXL),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 48,
                      color: AppleTheme.systemRed,
                    ),
                    const SizedBox(height: AppleTheme.spacingM),
                    Text(
                      'เกิดข้อผิดพลาด',
                      style: AppleTheme.headline.copyWith(
                        color: AppleTheme.label,
                      ),
                    ),
                    const SizedBox(height: AppleTheme.spacingS),
                    Text(
                      '${snapshot.error}',
                      style: AppleTheme.body.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final orders = snapshot.data ?? [];

          // Memoize filtered orders - only recompute if orders or filter changed
          if (_lastOrders != orders || _lastFilter != _selectedFilter) {
            switch (_selectedFilter) {
              case 'pending':
                _cachedFilteredOrders = orders
                    .where((o) => o.status == OrderStatus.pending)
                    .toList();
                break;
              case 'history':
                _cachedFilteredOrders = orders
                    .where(
                      (o) =>
                          o.status == OrderStatus.completed ||
                          o.status == OrderStatus.paid ||
                          o.status == OrderStatus.cancelled,
                    )
                    .toList();
                break;
              default:
                _cachedFilteredOrders = orders;
            }
            _lastOrders = orders;
            _lastFilter = _selectedFilter;
          }

          final filteredOrders = _cachedFilteredOrders ?? [];

          if (filteredOrders.isEmpty) {
            return Center(
              child: AppleCard(
                padding: const EdgeInsets.all(AppleTheme.spacingXXXL),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _selectedFilter == 'pending'
                          ? Icons.access_time_rounded
                          : Icons.receipt_long_outlined,
                      size: 64,
                      color: AppleTheme.tertiaryLabel,
                    ),
                    const SizedBox(height: AppleTheme.spacingM),
                    Text(
                      _selectedFilter == 'pending'
                          ? 'ไม่มีออเดอร์รอยืนยัน'
                          : _selectedFilter == 'history'
                          ? 'ไม่มีประวัติออเดอร์'
                          : 'ยังไม่มีออเดอร์',
                      style: AppleTheme.headline.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(AppleTheme.spacingM),
            itemCount: filteredOrders.length,
            itemBuilder: (context, index) {
              final order = filteredOrders[index];
              return RepaintBoundary(
                child: _buildOrderCard(context, order),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildOrderCard(BuildContext context, OrderModel order) {
    return AppleCard(
      margin: const EdgeInsets.only(bottom: AppleTheme.spacingM),
      padding: EdgeInsets.zero,
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => OrderDetailScreen(order: order),
          ),
        );
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.all(AppleTheme.spacingM),
            decoration: BoxDecoration(
              color: _getStatusColor(order.status).withOpacity(0.1),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(AppleTheme.radiusM),
                topRight: Radius.circular(AppleTheme.radiusM),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _getStatusColor(order.status).withOpacity(0.2),
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                  child: Center(
                    child: Text(
                      order.tableNumber,
                      style: AppleTheme.title3.copyWith(
                        color: _getStatusColor(order.status),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppleTheme.spacingM),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'โต๊ะ ${order.tableNumber}',
                        style: AppleTheme.headline.copyWith(
                          color: AppleTheme.label,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: AppleTheme.spacingXS),
                      Row(
                        children: [
                          Icon(
                            _getStatusIcon(order.status),
                            size: 16,
                            color: _getStatusColor(order.status),
                          ),
                          const SizedBox(width: AppleTheme.spacingXS),
                          Text(
                            _getStatusText(order.status),
                            style: AppleTheme.caption1.copyWith(
                              color: _getStatusColor(order.status),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppleTheme.spacingM,
                    vertical: AppleTheme.spacingXS,
                  ),
                  decoration: BoxDecoration(
                    color: AppleTheme.posAccent,
                    borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                  ),
                  child: Text(
                    '฿${order.totalPrice.toStringAsFixed(0)}',
                    style: AppleTheme.headline.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Content
          Padding(
            padding: const EdgeInsets.all(AppleTheme.spacingM),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.restaurant_menu_rounded,
                      size: 16,
                      color: AppleTheme.secondaryLabel,
                    ),
                    const SizedBox(width: AppleTheme.spacingXS),
                    Text(
                      '${order.items.length} รายการ',
                      style: AppleTheme.subheadline.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                    const SizedBox(width: AppleTheme.spacingM),
                    Icon(
                      Icons.people_rounded,
                      size: 16,
                      color: AppleTheme.secondaryLabel,
                    ),
                    const SizedBox(width: AppleTheme.spacingXS),
                    Text(
                      '${order.numberOfPeople} คน',
                      style: AppleTheme.subheadline.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppleTheme.spacingS),
                Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 16,
                      color: AppleTheme.tertiaryLabel,
                    ),
                    const SizedBox(width: AppleTheme.spacingXS),
                    Text(
                      _formatOrderTime(order.createdAt),
                      style: AppleTheme.caption1.copyWith(
                        color: AppleTheme.tertiaryLabel,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return AppleTheme.posAccent;
      case OrderStatus.confirmed:
        return AppleTheme.systemBlue;
      case OrderStatus.preparing:
        return AppleTheme.systemPurple;
      case OrderStatus.ready:
        return AppleTheme.systemGreen;
      case OrderStatus.completed:
        return AppleTheme.systemTeal;
      case OrderStatus.paid:
        return AppleTheme.systemGreen;
      case OrderStatus.cancelled:
        return AppleTheme.systemRed;
    }
  }

  IconData _getStatusIcon(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Icons.access_time_rounded;
      case OrderStatus.confirmed:
        return Icons.check_circle_outline_rounded;
      case OrderStatus.preparing:
        return Icons.restaurant_rounded;
      case OrderStatus.ready:
        return Icons.restaurant_menu_rounded;
      case OrderStatus.completed:
        return Icons.check_circle_rounded;
      case OrderStatus.paid:
        return Icons.payment_rounded;
      case OrderStatus.cancelled:
        return Icons.cancel_rounded;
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
        return 'จ่ายแล้ว';
      case OrderStatus.cancelled:
        return 'ยกเลิก';
    }
  }

  String _formatOrderTime(DateTime dateTime) {
    // Use cache for formatted dates (only cache for same minute to avoid stale data)
    final dateKey = DateTime(dateTime.year, dateTime.month, dateTime.day, dateTime.hour, dateTime.minute);
    if (_dateFormatCache.containsKey(dateKey)) {
      return _dateFormatCache[dateKey]!;
    }

    final now = DateTime.now();
    final difference = now.difference(dateTime);

    String formatted;
    if (difference.inMinutes < 1) {
      formatted = 'เมื่อสักครู่';
    } else if (difference.inMinutes < 60) {
      formatted = '${difference.inMinutes} นาทีที่แล้ว';
    } else if (difference.inHours < 24) {
      formatted = '${difference.inHours} ชั่วโมงที่แล้ว';
    } else {
      formatted = '${difference.inDays} วันที่แล้ว';
    }

    // Cache for 1 minute
    _dateFormatCache[dateKey] = formatted;
    if (_dateFormatCache.length > 100) {
      // Limit cache size
      _dateFormatCache.remove(_dateFormatCache.keys.first);
    }

    return formatted;
  }
}
